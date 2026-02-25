# Code Review Approval Begging Simulator

A satirical yet painfully accurate smart contract system that quantifies the emotional toll of waiting for code review approvals in modern software development workflows.

## Overview

The **Code Review Approval Begging Simulator** is a Clarity-based smart contract project that gamifies and measures two critical pain points in the code review process:

1. **Vacation Blocker Detection** - Identifies situations where your required reviewer is unreachable
2. **Comment Resolution Tedium Scoring** - Quantifies the soul-crushing repetition of addressing nitpicky comments

## Project Purpose

This project serves as both a humorous commentary on common development frustrations and a functional demonstration of Clarity smart contract development patterns including:

- Data mapping and storage
- Access control and ownership patterns
- Event emission for tracking state changes
- Statistical accumulation and reporting
- Error handling best practices

## Smart Contracts

### 1. approval-from-person-on-vacation-blocker-detector

Tracks pull requests stuck waiting for reviewers who are currently on vacation or otherwise unavailable.

**Key Features:**
- Register PRs with specific reviewer requirements
- Mark reviewers as on vacation with expected return dates
- Calculate waiting time and "frustration scores"
- Automated escalation suggestions
- Historical tracking of vacation-blocked PRs

**Core Functions:**
- `register-pull-request` - Record a new PR awaiting review
- `mark-reviewer-on-vacation` - Flag a reviewer as unavailable
- `calculate-blocker-severity` - Compute urgency based on wait time
- `suggest-alternate-reviewer` - Find available team members
- `get-vacation-status` - Check reviewer availability

### 2. comment-addressed-checkbox-clicking-tedium-score

Measures the repetitive burden of marking dozens of minor code review comments as "resolved."

**Key Features:**
- Track individual comment threads on PRs
- Categorize comments by type (nitpick, style, logic, security)
- Calculate tedium scores based on comment volume and type
- Generate "suffering metrics" for team retrospectives
- Identify repeat offenders of nitpicky commenting

**Core Functions:**
- `create-comment-thread` - Initialize a new review comment
- `mark-comment-resolved` - Check off an addressed comment
- `calculate-tedium-score` - Compute suffering index
- `get-nitpick-statistics` - Analyze comment patterns
- `generate-review-fatigue-report` - Summarize PR review burden

## Technical Architecture

### Data Structures

Both contracts utilize efficient Clarity data types:
- **Maps** for storing PR and comment metadata
- **Variables** for global counters and thresholds
- **Tuples** for complex data structures
- **Lists** for tracking multiple entities

### Security Model

- Ownership validation using `tx-sender`
- Input sanitization and bounds checking
- Safe arithmetic operations with overflow protection
- Explicit error codes for all failure modes

## Installation & Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- Node.js v16+ (for testing framework)
- Git

### Quick Start

```bash
# Clone the repository
git clone https://github.com/lindajames6048-coder/Code-Review-Approval-Begging-Simulator.git
cd Code-Review-Approval-Begging-Simulator

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local Clarinet console
clarinet console
```

## Development Workflow

This project uses a two-branch strategy:

- **main** - Production-ready code with comprehensive documentation
- **development** - Active development branch where contracts are implemented

## Testing

The project includes comprehensive test suites covering:

- Happy path functionality
- Edge cases and boundary conditions
- Error handling scenarios
- Integration between contract components

Run tests with:

```bash
npm test
```

## Usage Examples

### Registering a Blocked PR

```clarity
(contract-call? .approval-from-person-on-vacation-blocker-detector 
  register-pull-request
  u12345
  "Add user authentication"
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Recording Comment Resolution

```clarity
(contract-call? .comment-addressed-checkbox-clicking-tedium-score
  mark-comment-resolved
  u12345
  u42
  "nitpick")
```

## Contributing

This is a demonstration project, but contributions for improvements are welcome:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request (and hope it doesn't get vacation-blocked)

## Roadmap

Potential future enhancements:

- [ ] Integration with GitHub API for real-time PR tracking
- [ ] Slack/Discord notifications for vacation blockers
- [ ] Machine learning for predicting review delays
- [ ] Gamification with NFT badges for "most patient developer"
- [ ] Analytics dashboard for team review health metrics

## License

MIT License - Because even satire should be open source

## Acknowledgments

Dedicated to every developer who has ever:
- Pinged a reviewer 5 times in one day
- Resolved 50+ "add a space here" comments
- Watched their PR gather dust for two weeks
- Considered quitting tech to become a goat farmer

*May your reviews be swift and your merge conflicts few.*

## Contact

Project Maintainer: lindajames6048-coder
GitHub: [@lindajames6048-coder](https://github.com/lindajames6048-coder)

---

**Disclaimer:** This project is intended as humorous commentary. Any resemblance to actual code review nightmares is purely coincidental (but also completely intentional).
