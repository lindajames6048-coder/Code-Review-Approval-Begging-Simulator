;; Code Review Approval Begging Simulator - Comment Tedium Score Tracker
;; Measures the repetitive burden of marking review comments as resolved

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-resolved (err u202))
(define-constant err-invalid-input (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-type (err u205))

;; Comment type weights for tedium calculation
(define-constant nitpick-weight u5)
(define-constant style-weight u3)
(define-constant logic-weight u2)
(define-constant security-weight u1)

;; Tedium severity thresholds
(define-constant low-tedium-threshold u50)
(define-constant medium-tedium-threshold u150)
(define-constant high-tedium-threshold u300)
(define-constant critical-tedium-threshold u500)

;; Data Variables
(define-data-var next-comment-id uint u1)
(define-data-var total-comments-resolved uint u0)
(define-data-var total-nitpick-count uint u0)
(define-data-var global-tedium-score uint u0)

;; Data Maps
(define-map comment-threads
  { comment-id: uint }
  {
    pr-id: uint,
    author: principal,
    reviewer: principal,
    comment-type: (string-ascii 20),
    created-at-block: uint,
    is-resolved: bool,
    resolution-block: uint,
    tedium-contribution: uint
  }
)

(define-map pr-comment-stats
  { pr-id: uint }
  {
    total-comments: uint,
    resolved-comments: uint,
    nitpick-count: uint,
    style-count: uint,
    logic-count: uint,
    security-count: uint,
    cumulative-tedium: uint,
    pr-author: principal
  }
)

(define-map reviewer-nitpick-stats
  { reviewer: principal }
  {
    total-nitpicks: uint,
    total-comments: uint,
    nitpick-percentage: uint,
    reputation-score: uint
  }
)

(define-map author-suffering-index
  { author: principal }
  {
    total-prs: uint,
    total-comments-addressed: uint,
    total-tedium-score: uint,
    average-comments-per-pr: uint,
    most-tedious-pr-id: uint
  }
)

;; Read-only functions

(define-read-only (get-comment-thread (comment-id uint))
  (map-get? comment-threads { comment-id: comment-id })
)

(define-read-only (get-pr-stats (pr-id uint))
  (map-get? pr-comment-stats { pr-id: pr-id })
)

(define-read-only (get-reviewer-stats (reviewer principal))
  (map-get? reviewer-nitpick-stats { reviewer: reviewer })
)

(define-read-only (get-author-suffering (author principal))
  (map-get? author-suffering-index { author: author })
)

(define-read-only (get-global-tedium-score)
  (var-get global-tedium-score)
)

(define-read-only (get-total-nitpicks)
  (var-get total-nitpick-count)
)

(define-read-only (calculate-comment-weight (comment-type (string-ascii 20)))
  (if (is-eq comment-type "nitpick")
    nitpick-weight
    (if (is-eq comment-type "style")
      style-weight
      (if (is-eq comment-type "logic")
        logic-weight
        (if (is-eq comment-type "security")
          security-weight
          u1
        )
      )
    )
  )
)

(define-read-only (get-tedium-severity (tedium-score uint))
  (if (>= tedium-score critical-tedium-threshold)
    "soul-crushing"
    (if (>= tedium-score high-tedium-threshold)
      "exhausting"
      (if (>= tedium-score medium-tedium-threshold)
        "draining"
        (if (>= tedium-score low-tedium-threshold)
          "annoying"
          "tolerable"
        )
      )
    )
  )
)

;; Public functions

(define-public (initialize-pr-tracking (pr-id uint))
  (begin
    (asserts! (is-none (map-get? pr-comment-stats { pr-id: pr-id })) err-already-resolved)
    
    (map-set pr-comment-stats
      { pr-id: pr-id }
      {
        total-comments: u0,
        resolved-comments: u0,
        nitpick-count: u0,
        style-count: u0,
        logic-count: u0,
        security-count: u0,
        cumulative-tedium: u0,
        pr-author: tx-sender
      }
    )
    
    (ok true)
  )
)

(define-public (create-comment-thread (pr-id uint) (reviewer principal) (comment-type (string-ascii 20)))
  (let
    (
      (comment-id (var-get next-comment-id))
      (pr-stats (unwrap! (map-get? pr-comment-stats { pr-id: pr-id }) err-not-found))
      (weight (calculate-comment-weight comment-type))
    )
    (asserts! (or 
      (is-eq comment-type "nitpick")
      (or (is-eq comment-type "style")
        (or (is-eq comment-type "logic")
          (is-eq comment-type "security")
        )
      )
    ) err-invalid-type)
    
    (map-set comment-threads
      { comment-id: comment-id }
      {
        pr-id: pr-id,
        author: (get pr-author pr-stats),
        reviewer: reviewer,
        comment-type: comment-type,
        created-at-block: stacks-block-height,
        is-resolved: false,
        resolution-block: u0,
        tedium-contribution: weight
      }
    )
    
    ;; Update PR stats
    (map-set pr-comment-stats
      { pr-id: pr-id }
      (merge pr-stats {
        total-comments: (+ (get total-comments pr-stats) u1),
        nitpick-count: (if (is-eq comment-type "nitpick") 
          (+ (get nitpick-count pr-stats) u1)
          (get nitpick-count pr-stats)
        ),
        style-count: (if (is-eq comment-type "style")
          (+ (get style-count pr-stats) u1)
          (get style-count pr-stats)
        ),
        logic-count: (if (is-eq comment-type "logic")
          (+ (get logic-count pr-stats) u1)
          (get logic-count pr-stats)
        ),
        security-count: (if (is-eq comment-type "security")
          (+ (get security-count pr-stats) u1)
          (get security-count pr-stats)
        )
      })
    )
    
    ;; Update reviewer stats
    (update-reviewer-nitpick-stats reviewer comment-type)
    
    (var-set next-comment-id (+ comment-id u1))
    (ok comment-id)
  )
)

(define-public (mark-comment-resolved (comment-id uint))
  (let
    (
      (comment-data (unwrap! (map-get? comment-threads { comment-id: comment-id }) err-not-found))
      (pr-id (get pr-id comment-data))
      (pr-stats (unwrap! (map-get? pr-comment-stats { pr-id: pr-id }) err-not-found))
    )
    (asserts! (is-eq (get author comment-data) tx-sender) err-unauthorized)
    (asserts! (not (get is-resolved comment-data)) err-already-resolved)
    
    (map-set comment-threads
      { comment-id: comment-id }
      (merge comment-data {
        is-resolved: true,
        resolution-block: stacks-block-height
      })
    )
    
    (let ((tedium-add (get tedium-contribution comment-data)))
      (map-set pr-comment-stats
        { pr-id: pr-id }
        (merge pr-stats {
          resolved-comments: (+ (get resolved-comments pr-stats) u1),
          cumulative-tedium: (+ (get cumulative-tedium pr-stats) tedium-add)
        })
      )
      
      (var-set total-comments-resolved (+ (var-get total-comments-resolved) u1))
      (var-set global-tedium-score (+ (var-get global-tedium-score) tedium-add))
      
      (if (is-eq (get comment-type comment-data) "nitpick")
        (var-set total-nitpick-count (+ (var-get total-nitpick-count) u1))
        true
      )
    )
    
    (ok true)
  )
)

(define-public (calculate-pr-tedium-score (pr-id uint))
  (let
    (
      (pr-stats (unwrap! (map-get? pr-comment-stats { pr-id: pr-id }) err-not-found))
    )
    (ok (get cumulative-tedium pr-stats))
  )
)

(define-public (generate-suffering-report (pr-id uint))
  (let
    (
      (pr-stats (unwrap! (map-get? pr-comment-stats { pr-id: pr-id }) err-not-found))
      (tedium-score (get cumulative-tedium pr-stats))
      (author (get pr-author pr-stats))
    )
    (asserts! (is-eq author tx-sender) err-unauthorized)
    
    ;; Update author suffering index
    (match (map-get? author-suffering-index { author: author })
      existing-data
        (let
          (
            (new-total-prs (+ (get total-prs existing-data) u1))
            (new-total-comments (+ (get total-comments-addressed existing-data) (get resolved-comments pr-stats)))
            (new-total-tedium (+ (get total-tedium-score existing-data) tedium-score))
          )
          (map-set author-suffering-index
            { author: author }
            {
              total-prs: new-total-prs,
              total-comments-addressed: new-total-comments,
              total-tedium-score: new-total-tedium,
              average-comments-per-pr: (/ new-total-comments new-total-prs),
              most-tedious-pr-id: (if (> tedium-score (get total-tedium-score existing-data))
                pr-id
                (get most-tedious-pr-id existing-data)
              )
            }
          )
        )
      (map-set author-suffering-index
        { author: author }
        {
          total-prs: u1,
          total-comments-addressed: (get resolved-comments pr-stats),
          total-tedium-score: tedium-score,
          average-comments-per-pr: (get resolved-comments pr-stats),
          most-tedious-pr-id: pr-id
        }
      )
    )
    
    (ok tedium-score)
  )
)

;; Private functions

(define-private (update-reviewer-nitpick-stats (reviewer principal) (comment-type (string-ascii 20)))
  (match (map-get? reviewer-nitpick-stats { reviewer: reviewer })
    existing-stats
      (let
        (
          (new-total (+ (get total-comments existing-stats) u1))
          (new-nitpicks (if (is-eq comment-type "nitpick")
            (+ (get total-nitpicks existing-stats) u1)
            (get total-nitpicks existing-stats)
          ))
        )
        (map-set reviewer-nitpick-stats
          { reviewer: reviewer }
          {
            total-nitpicks: new-nitpicks,
            total-comments: new-total,
            nitpick-percentage: (/ (* new-nitpicks u100) new-total),
            reputation-score: (- u100 (/ (* new-nitpicks u100) new-total))
          }
        )
      )
    (map-set reviewer-nitpick-stats
      { reviewer: reviewer }
      {
        total-nitpicks: (if (is-eq comment-type "nitpick") u1 u0),
        total-comments: u1,
        nitpick-percentage: (if (is-eq comment-type "nitpick") u100 u0),
        reputation-score: (if (is-eq comment-type "nitpick") u0 u100)
      }
    )
  )
)

;; title: comment-addressed-checkbox-clicking-tedium-score
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

