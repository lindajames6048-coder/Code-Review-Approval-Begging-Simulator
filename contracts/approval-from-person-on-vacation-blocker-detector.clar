;; Code Review Approval Begging Simulator - Vacation Blocker Detector
;; Tracks pull requests stuck waiting for reviewers who are on vacation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-reviewer-not-on-vacation (err u105))
(define-constant err-invalid-date (err u106))

;; Frustration severity thresholds (in blocks)
(define-constant low-severity-threshold u1000)
(define-constant medium-severity-threshold u2500)
(define-constant high-severity-threshold u5000)
(define-constant critical-severity-threshold u10000)

;; Data Variables
(define-data-var next-pr-id uint u1)
(define-data-var total-blocked-prs uint u0)
(define-data-var total-vacation-days uint u0)

;; Data Maps
(define-map pull-requests
  { pr-id: uint }
  {
    author: principal,
    title: (string-ascii 256),
    required-reviewer: principal,
    created-at-block: uint,
    is-blocked: bool,
    frustration-score: uint,
    status: (string-ascii 20)
  }
)

(define-map reviewer-vacation-status
  { reviewer: principal }
  {
    is-on-vacation: bool,
    vacation-start: uint,
    vacation-end: uint,
    total-blocking-count: uint
  }
)

(define-map pr-waiting-stats
  { pr-id: uint }
  {
    total-wait-blocks: uint,
    reminder-count: uint,
    last-ping-block: uint,
    escalation-level: uint
  }
)

(define-map alternate-reviewers
  { original-reviewer: principal, pr-id: uint }
  {
    suggested-reviewer: principal,
    suggestion-block: uint,
    was-accepted: bool
  }
)

;; Read-only functions

(define-read-only (get-pull-request (pr-id uint))
  (map-get? pull-requests { pr-id: pr-id })
)

(define-read-only (get-vacation-status (reviewer principal))
  (map-get? reviewer-vacation-status { reviewer: reviewer })
)

(define-read-only (get-waiting-stats (pr-id uint))
  (map-get? pr-waiting-stats { pr-id: pr-id })
)

(define-read-only (is-reviewer-on-vacation (reviewer principal))
  (match (map-get? reviewer-vacation-status { reviewer: reviewer })
    vacation-data (get is-on-vacation vacation-data)
    false
  )
)

(define-read-only (get-total-blocked-prs)
  (var-get total-blocked-prs)
)

(define-read-only (get-next-pr-id)
  (var-get next-pr-id)
)

(define-read-only (calculate-wait-time (pr-id uint))
  (match (map-get? pull-requests { pr-id: pr-id })
    pr-data 
      (let ((wait-blocks (- stacks-block-height (get created-at-block pr-data))))
        (ok wait-blocks)
      )
    err-not-found
  )
)

(define-read-only (get-blocker-severity (pr-id uint))
  (match (calculate-wait-time pr-id)
    success
      (if (>= success critical-severity-threshold)
        (ok "critical")
        (if (>= success high-severity-threshold)
          (ok "high")
          (if (>= success medium-severity-threshold)
            (ok "medium")
            (ok "low")
          )
        )
      )
    error err-not-found
  )
)

;; Public functions

(define-public (register-pull-request (title (string-ascii 256)) (required-reviewer principal))
  (let
    (
      (pr-id (var-get next-pr-id))
    )
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (not (is-eq required-reviewer tx-sender)) err-invalid-input)
    
    (map-set pull-requests
      { pr-id: pr-id }
      {
        author: tx-sender,
        title: title,
        required-reviewer: required-reviewer,
        created-at-block: stacks-block-height,
        is-blocked: (is-reviewer-on-vacation required-reviewer),
        frustration-score: u0,
        status: "pending"
      }
    )
    
    (map-set pr-waiting-stats
      { pr-id: pr-id }
      {
        total-wait-blocks: u0,
        reminder-count: u0,
        last-ping-block: stacks-block-height,
        escalation-level: u0
      }
    )
    
    (if (is-reviewer-on-vacation required-reviewer)
      (var-set total-blocked-prs (+ (var-get total-blocked-prs) u1))
      true
    )
    
    (var-set next-pr-id (+ pr-id u1))
    (ok pr-id)
  )
)

(define-public (mark-reviewer-on-vacation (reviewer principal) (vacation-end-block uint))
  (begin
    (asserts! (> vacation-end-block stacks-block-height) err-invalid-date)
    
    (match (map-get? reviewer-vacation-status { reviewer: reviewer })
      existing-data
        (map-set reviewer-vacation-status
          { reviewer: reviewer }
          {
            is-on-vacation: true,
            vacation-start: stacks-block-height,
            vacation-end: vacation-end-block,
            total-blocking-count: (+ (get total-blocking-count existing-data) u1)
          }
        )
      (map-set reviewer-vacation-status
        { reviewer: reviewer }
        {
          is-on-vacation: true,
          vacation-start: stacks-block-height,
          vacation-end: vacation-end-block,
          total-blocking-count: u1
        }
      )
    )
    
    (let ((vacation-duration (- vacation-end-block stacks-block-height)))
      (var-set total-vacation-days (+ (var-get total-vacation-days) vacation-duration))
    )
    
    (ok true)
  )
)

(define-public (mark-reviewer-returned (reviewer principal))
  (begin
    (asserts! (is-reviewer-on-vacation reviewer) err-reviewer-not-on-vacation)
    
    (match (map-get? reviewer-vacation-status { reviewer: reviewer })
      vacation-data
        (begin
          (map-set reviewer-vacation-status
            { reviewer: reviewer }
            (merge vacation-data { is-on-vacation: false })
          )
          (ok true)
        )
      err-not-found
    )
  )
)

(define-public (update-frustration-score (pr-id uint))
  (let
    (
      (pr-data (unwrap! (map-get? pull-requests { pr-id: pr-id }) err-not-found))
      (wait-time (unwrap! (calculate-wait-time pr-id) err-not-found))
      (is-blocked (get is-blocked pr-data))
    )
    (asserts! (is-eq (get author pr-data) tx-sender) err-unauthorized)
    
    (let
      (
        (base-score wait-time)
        (blocker-multiplier (if is-blocked u3 u1))
        (new-score (* base-score blocker-multiplier))
      )
      (map-set pull-requests
        { pr-id: pr-id }
        (merge pr-data { frustration-score: new-score })
      )
      (ok new-score)
    )
  )
)

(define-public (send-reminder (pr-id uint))
  (let
    (
      (pr-data (unwrap! (map-get? pull-requests { pr-id: pr-id }) err-not-found))
      (stats (unwrap! (map-get? pr-waiting-stats { pr-id: pr-id }) err-not-found))
    )
    (asserts! (is-eq (get author pr-data) tx-sender) err-unauthorized)
    
    (map-set pr-waiting-stats
      { pr-id: pr-id }
      {
        total-wait-blocks: (get total-wait-blocks stats),
        reminder-count: (+ (get reminder-count stats) u1),
        last-ping-block: stacks-block-height,
        escalation-level: (get escalation-level stats)
      }
    )
    
    (ok (+ (get reminder-count stats) u1))
  )
)

(define-public (suggest-alternate-reviewer (pr-id uint) (suggested-reviewer principal))
  (let
    (
      (pr-data (unwrap! (map-get? pull-requests { pr-id: pr-id }) err-not-found))
    )
    (asserts! (not (is-reviewer-on-vacation suggested-reviewer)) err-invalid-input)
    (asserts! (not (is-eq suggested-reviewer (get required-reviewer pr-data))) err-invalid-input)
    
    (map-set alternate-reviewers
      { original-reviewer: (get required-reviewer pr-data), pr-id: pr-id }
      {
        suggested-reviewer: suggested-reviewer,
        suggestion-block: stacks-block-height,
        was-accepted: false
      }
    )
    
    (ok suggested-reviewer)
  )
)

(define-public (close-pull-request (pr-id uint))
  (let
    (
      (pr-data (unwrap! (map-get? pull-requests { pr-id: pr-id }) err-not-found))
    )
    (asserts! (is-eq (get author pr-data) tx-sender) err-unauthorized)
    
    (map-set pull-requests
      { pr-id: pr-id }
      (merge pr-data { status: "closed" })
    )
    
    (if (get is-blocked pr-data)
      (var-set total-blocked-prs (- (var-get total-blocked-prs) u1))
      true
    )
    
    (ok true)
  )
)

