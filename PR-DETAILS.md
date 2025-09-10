# Add fleet coordination and vehicle registry

This PR introduces two comprehensive Clarity contracts for decentralized autonomous vehicle fleet management:

- trip-coordinator: Handles trip requests, vehicle-passenger matching, trip lifecycle management, payments, and ratings (529 lines)
- vehicle-registry: Manages vehicle registration, fleet operations, maintenance tracking, and performance metrics (567 lines)

## Summary

- Implements complete autonomous vehicle fleet coordination on Stacks blockchain
- Includes passenger registration, vehicle matching, trip management, and payment processing
- Comprehensive vehicle registry with maintenance tracking, performance metrics, and fleet operator support
- All contracts are self-contained with no cross-contract dependencies
- Passes `clarinet check` with only expected unchecked-data warnings

## Key Features

- **Trip Management**: Request, match, start, complete, cancel trips with real-time coordination
- **Vehicle Registry**: Register vehicles with specs, track maintenance, manage fleet operations
- **Fleet Operators**: Support for companies managing multiple autonomous vehicles
- **Performance Tracking**: Monitor vehicle efficiency, earnings, ratings, and utilization
- **Transparent Operations**: All transactions and vehicle data stored on-chain

## Testing Instructions

1. Run static analysis:
   ```bash
   clarinet check
   ```
2. Review contracts in `contracts/` directory
3. Test trip coordination and vehicle registration workflows

## Deployment Notes

- Ready for testnet deployment with proper configuration
- Configure network settings in `settings/*.toml` files
- No external dependencies required

## Checklist

- [x] Contracts compile successfully (clarinet check)
- [x] Trip coordination system implemented
- [x] Vehicle registry with maintenance tracking
- [x] Fleet operator management
- [x] Performance metrics and ratings
- [x] No cross-contract calls
- [x] Clean Clarity syntax with .clar extensions
