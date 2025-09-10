# Decentralized Autonomous Vehicle Fleet Management

A blockchain-based platform for coordinating autonomous vehicle fleets, managing trip requests, and handling vehicle registry on the Stacks network using Clarity smart contracts.

## Overview

This repository contains a Clarinet workspace for two Clarity smart contracts:

- trip-coordinator: Manages trip requests, matches vehicles to passengers, handles trip lifecycle, and coordinates fleet operations.
- vehicle-registry: Maintains a registry of autonomous vehicles, tracks vehicle status, ownership, and operational metrics.

The system enables decentralized coordination of autonomous vehicle fleets without relying on centralized ride-sharing platforms.

## Features

- **Trip Management**: Request, match, start, complete, and cancel trips with transparent coordination.
- **Vehicle Registry**: Register vehicles, track operational status, maintenance records, and performance metrics.
- **Fleet Coordination**: Automated matching of trip requests to available vehicles based on location and capacity.
- **Transparent Operations**: All fleet operations recorded on-chain for accountability and transparency.
- **Decentralized Governance**: Vehicle owners and passengers participate directly in the network.

## Project Structure

- contracts/
  - trip-coordinator.clar
  - vehicle-registry.clar
- settings/
  - Devnet.toml, Testnet.toml, Mainnet.toml
- Clarinet.toml, package.json, vitest.config.js, tsconfig.json

## Development

1. Install prerequisites:
   - Node.js LTS
   - Clarinet (via npm or binary)
   - Git and GitHub CLI

2. Set up the workspace:
   ```bash
   echo "y" | clarinet new decentralized-autonomous-vehicle-fleet-management
   ```

3. Create contracts:
   ```bash
   clarinet contract new trip-coordinator
   clarinet contract new vehicle-registry
   ```

4. Check syntax:
   ```bash
   clarinet check
   ```

## Contracts

### trip-coordinator
- Create and manage trip requests with pickup/dropoff locations.
- Match available vehicles to passenger requests.
- Handle trip lifecycle: request -> match -> start -> complete.
- Calculate and distribute payments between passengers and vehicle owners.
- Track trip history and ratings.

### vehicle-registry
- Register autonomous vehicles with specifications and capabilities.
- Track vehicle availability, location, and operational status.
- Maintain vehicle performance metrics and maintenance records.
- Handle vehicle owner management and permissions.
- Coordinate fleet-wide operations and scheduling.

## Use Cases

- **Autonomous Vehicle Owners**: Register vehicles and earn from trip fees.
- **Passengers**: Request rides with transparent pricing and vehicle selection.
- **Fleet Operators**: Manage multiple vehicles and optimize operations.
- **Regulatory Bodies**: Monitor fleet operations and ensure compliance.

## Testing

- Use `clarinet check` for static analysis.
- Add comprehensive tests under `tests/` using vitest.
- Test trip matching algorithms and vehicle coordination logic.

## Security Notes

- No cross-contract calls or traits used by design for maximum simplicity.
- All vehicle and trip data stored on-chain for transparency.
- Access controls implemented for vehicle owners and administrators.
- Regular security audits recommended before mainnet deployment.

## License

MIT
