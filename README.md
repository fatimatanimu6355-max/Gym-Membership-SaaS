# Gym Membership SaaS

## Overview

Gym-Membership-SaaS is a blockchain-based membership management system built on Stacks using Clarity smart contracts. This platform addresses the common gym membership problem: users pay monthly but rarely use the service.

The system implements three core contracts that handle different aspects of gym membership economics:

1. **January Resolution Traffic Spike** - Manages the massive influx of new members at the start of the year
2. **Guilt-Based Billing** - Implements dynamic pricing that increases for inactive members
3. **Tomorrow Promise Retry** - Tracks and manages recurring membership commitments

## Problem Statement

Traditional gym memberships suffer from:
- High sign-up rates in January followed by steep drop-offs by February
- Fixed pricing regardless of actual usage
- No accountability for unused memberships
- Poor user engagement and retention

## Solution

This decentralized system uses smart contracts to:
- Track membership usage and activity patterns
- Implement dynamic pricing based on engagement
- Create transparent billing mechanisms
- Provide automated scheduling and commitment tracking
- Enable guilt-free membership management

## Architecture

### Contract 1: January Resolution Traffic Spike
Handles the surge in new memberships during peak enrollment periods. This contract:
- Manages capacity constraints during high-traffic periods
- Implements waitlist functionality
- Tracks member enrollment dates
- Provides analytics on signup patterns

### Contract 2: Guilt-Based Billing
Implements a usage-aware billing system where:
- Inactive members pay progressively higher fees
- Active members receive discounts
- Billing adjusts automatically based on check-in frequency
- Members can view their usage history

### Contract 3: Tomorrow Promise Retry
Manages recurring commitments and rescheduling:
- Tracks workout promises and their fulfillment
- Allows members to reschedule commitments
- Implements retry logic for missed sessions
- Provides streak tracking and motivation

## Features

- **Blockchain-Based**: Transparent, immutable membership records
- **Dynamic Pricing**: Fair billing based on actual usage
- **Automated Tracking**: Smart contract-based activity monitoring
- **User Accountability**: Clear visibility into membership value
- **Flexible Scheduling**: Easy commitment management

## Technology Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Version Control**: Git


## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet for testing
- Node.js (for running tests)

### Installation

```bash
git clone https://github.com/fauziyyaabdul3090-oss/Gym-Membership-SaaS.git
cd Gym-Membership-SaaS
npm install
clarinet check
```

### Testing

Run the test suite to verify contract functionality:

```bash
clarinet test
```

## Contract Interaction

### January Resolution Traffic Spike
```clarity
;; Enroll a new member
(contract-call? .january-resolution-traffic-spike enroll-member)

;; Check current capacity
(contract-call? .january-resolution-traffic-spike get-current-capacity)
```

### Guilt-Based Billing
```clarity
;; Check in to the gym
(contract-call? .guilt-based-billing check-in)

;; Get current billing rate
(contract-call? .guilt-based-billing get-billing-rate tx-sender)
```

### Tomorrow Promise Retry
```clarity
;; Create a workout promise
(contract-call? .tomorrow-promise-retry create-promise u1234567890)

;; Reschedule a promise
(contract-call? .tomorrow-promise-retry reschedule-promise u1)
```

## Development

### Project Structure
```
Gym-Membership-SaaS/
├── contracts/           # Clarity smart contracts
├── tests/              # Contract tests
├── settings/           # Network configurations
├── Clarinet.toml       # Clarinet configuration
└── package.json        # Node.js dependencies
```

### Running Tests
```bash
clarinet test
```

### Deploying Contracts
```bash
clarinet deploy --testnet
```

## Use Cases

1. **Gym Owners**: Track membership patterns, optimize capacity, implement fair billing
2. **Gym Members**: Transparent pricing, commitment tracking, motivation tools
3. **Fitness Platforms**: Integration with existing gym management systems
4. **Health Apps**: Connect workout data with membership contracts

## Future Enhancements

- Integration with IoT gym equipment for automatic check-ins
- NFT-based membership badges and achievements
- Multi-gym network support
- Social features for community engagement
- Mobile app integration

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License - see LICENSE file for details

## Contact

For questions or support, please open an issue on GitHub.

## Acknowledgments

Built with Clarity and Clarinet on the Stacks blockchain.
