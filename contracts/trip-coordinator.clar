;; trip-coordinator
;; Autonomous vehicle fleet trip coordination and management contract

;; Constants for error codes
(define-constant err-owner-only (err u300))
(define-constant err-not-authorized (err u301))
(define-constant err-vehicle-not-found (err u302))
(define-constant err-trip-not-found (err u303))
(define-constant err-invalid-trip-state (err u304))
(define-constant err-insufficient-payment (err u305))
(define-constant err-vehicle-unavailable (err u306))
(define-constant err-passenger-not-registered (err u307))
(define-constant err-trip-already-exists (err u308))
(define-constant err-invalid-coordinates (err u309))
(define-constant err-invalid-distance (err u310))
(define-constant err-payment-failed (err u311))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Trip status constants
(define-constant trip-requested u0)
(define-constant trip-matched u1)
(define-constant trip-in-progress u2)
(define-constant trip-completed u3)
(define-constant trip-cancelled u4)
(define-constant trip-disputed u5)

;; Vehicle status constants
(define-constant vehicle-available u0)
(define-constant vehicle-assigned u1)
(define-constant vehicle-in-trip u2)
(define-constant vehicle-maintenance u3)
(define-constant vehicle-offline u4)

;; Passenger registry
(define-map passengers
  { passenger: principal }
  {
    name: (string-ascii 64),
    phone: (string-ascii 20),
    registration-block: uint,
    total-trips: uint,
    total-spent: uint,
    average-rating: uint,
    is-active: bool
  }
)

;; Vehicle registry (simplified - could be separate contract)
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    model: (string-ascii 32),
    license-plate: (string-ascii 16),
    capacity: uint,
    current-location-lat: int,
    current-location-lng: int,
    status: uint,
    total-trips: uint,
    total-earnings: uint,
    average-rating: uint,
    is-active: bool
  }
)

;; Trip records
(define-map trips
  { trip-id: uint }
  {
    passenger: principal,
    vehicle-id: uint,
    pickup-lat: int,
    pickup-lng: int,
    dropoff-lat: int,
    dropoff-lng: int,
    requested-time: uint,
    matched-time: (optional uint),
    start-time: (optional uint),
    end-time: (optional uint),
    distance-km: uint,
    base-fare: uint,
    total-fare: uint,
    status: uint,
    passenger-rating: (optional uint),
    vehicle-rating: (optional uint),
    trip-notes: (string-ascii 256)
  }
)

;; Trip counter for unique IDs
(define-data-var trip-counter uint u0)

;; Vehicle counter for unique IDs
(define-data-var vehicle-counter uint u0)

;; Pricing configuration
(define-data-var base-fare-per-km uint u100) ;; Base fare in credits per km
(define-data-var surge-multiplier uint u100) ;; Surge pricing (100 = 1.0x)
(define-data-var platform-fee-percent uint u10) ;; Platform fee percentage

;; Fleet statistics
(define-data-var total-trips uint u0)
(define-data-var total-passengers uint u0)
(define-data-var total-vehicles uint u0)
(define-data-var total-distance-km uint u0)
(define-data-var total-revenue uint u0)

;; Available vehicles mapping for quick lookup
(define-map available-vehicles
  { region: (string-ascii 32) }
  { vehicle-count: uint }
)

;; Trip-to-vehicle mapping
(define-map trip-vehicle-mapping
  { trip-id: uint }
  { vehicle-id: uint, assigned-block: uint }
)

;; Vehicle owner management
(define-map vehicle-owners
  { owner: principal }
  {
    total-vehicles: uint,
    total-earnings: uint,
    is-verified: bool,
    registration-block: uint
  }
)

;; Public function to register as a passenger
(define-public (register-passenger (name (string-ascii 64)) (phone (string-ascii 20)))
  (let
    (
      (caller tx-sender)
      (existing-passenger (map-get? passengers { passenger: caller }))
    )
    (asserts! (is-none existing-passenger) (err u312))
    (asserts! (> (len name) u0) (err u313))
    (asserts! (> (len phone) u0) (err u314))
    (map-set passengers
      { passenger: caller }
      {
        name: name,
        phone: phone,
        registration-block: block-height,
        total-trips: u0,
        total-spent: u0,
        average-rating: u0,
        is-active: true
      }
    )
    (var-set total-passengers (+ (var-get total-passengers) u1))
    (ok true)
  )
)

;; Public function to register a vehicle (vehicle owner only)
(define-public (register-vehicle (model (string-ascii 32)) (license-plate (string-ascii 16)) (capacity uint) (initial-lat int) (initial-lng int))
  (let
    (
      (caller tx-sender)
      (vehicle-id (+ (var-get vehicle-counter) u1))
      (owner-data (default-to { total-vehicles: u0, total-earnings: u0, is-verified: false, registration-block: block-height } (map-get? vehicle-owners { owner: caller })))
    )
    (asserts! (> (len model) u0) (err u315))
    (asserts! (> (len license-plate) u0) (err u316))
    (asserts! (> capacity u0) (err u317))
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: caller,
        model: model,
        license-plate: license-plate,
        capacity: capacity,
        current-location-lat: initial-lat,
        current-location-lng: initial-lng,
        status: vehicle-available,
        total-trips: u0,
        total-earnings: u0,
        average-rating: u0,
        is-active: true
      }
    )
    (map-set vehicle-owners
      { owner: caller }
      (merge owner-data { total-vehicles: (+ (get total-vehicles owner-data) u1) })
    )
    (var-set vehicle-counter vehicle-id)
    (var-set total-vehicles (+ (var-get total-vehicles) u1))
    (ok vehicle-id)
  )
)

;; Public function to request a trip
(define-public (request-trip (pickup-lat int) (pickup-lng int) (dropoff-lat int) (dropoff-lng int))
  (let
    (
      (caller tx-sender)
      (trip-id (+ (var-get trip-counter) u1))
      (passenger-data (unwrap! (map-get? passengers { passenger: caller }) err-passenger-not-registered))
      (estimated-distance (calculate-distance pickup-lat pickup-lng dropoff-lat dropoff-lng))
      (base-fare (* estimated-distance (var-get base-fare-per-km)))
    )
    (asserts! (get is-active passenger-data) err-not-authorized)
    (asserts! (and (>= pickup-lat -90000000) (<= pickup-lat 90000000)) err-invalid-coordinates)
    (asserts! (and (>= pickup-lng -180000000) (<= pickup-lng 180000000)) err-invalid-coordinates)
    (asserts! (and (>= dropoff-lat -90000000) (<= dropoff-lat 90000000)) err-invalid-coordinates)
    (asserts! (and (>= dropoff-lng -180000000) (<= dropoff-lng 180000000)) err-invalid-coordinates)
    
    (map-set trips
      { trip-id: trip-id }
      {
        passenger: caller,
        vehicle-id: u0, ;; Will be set when matched
        pickup-lat: pickup-lat,
        pickup-lng: pickup-lng,
        dropoff-lat: dropoff-lat,
        dropoff-lng: dropoff-lng,
        requested-time: block-height,
        matched-time: none,
        start-time: none,
        end-time: none,
        distance-km: estimated-distance,
        base-fare: base-fare,
        total-fare: base-fare,
        status: trip-requested,
        passenger-rating: none,
        vehicle-rating: none,
        trip-notes: ""
      }
    )
    
    (var-set trip-counter trip-id)
    (var-set total-trips (+ (var-get total-trips) u1))
    (ok trip-id)
  )
)

;; Public function to match vehicle to trip (vehicle owner only)
(define-public (match-trip (trip-id uint) (vehicle-id uint))
  (let
    (
      (caller tx-sender)
      (trip-data (unwrap! (map-get? trips { trip-id: trip-id }) err-trip-not-found))
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (is-eq (get status trip-data) trip-requested) err-invalid-trip-state)
    (asserts! (is-eq (get status vehicle-data) vehicle-available) err-vehicle-unavailable)
    (asserts! (get is-active vehicle-data) err-vehicle-unavailable)
    
    ;; Update trip with matched vehicle
    (map-set trips
      { trip-id: trip-id }
      (merge trip-data {
        vehicle-id: vehicle-id,
        matched-time: (some block-height),
        status: trip-matched
      })
    )
    
    ;; Update vehicle status
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data { status: vehicle-assigned })
    )
    
    ;; Record mapping
    (map-set trip-vehicle-mapping
      { trip-id: trip-id }
      { vehicle-id: vehicle-id, assigned-block: block-height }
    )
    
    (ok true)
  )
)

;; Public function to start trip (vehicle owner only)
(define-public (start-trip (trip-id uint))
  (let
    (
      (caller tx-sender)
      (trip-data (unwrap! (map-get? trips { trip-id: trip-id }) err-trip-not-found))
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id trip-data) }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (is-eq (get status trip-data) trip-matched) err-invalid-trip-state)
    
    ;; Update trip status
    (map-set trips
      { trip-id: trip-id }
      (merge trip-data {
        start-time: (some block-height),
        status: trip-in-progress
      })
    )
    
    ;; Update vehicle status
    (map-set vehicles
      { vehicle-id: (get vehicle-id trip-data) }
      (merge vehicle-data { status: vehicle-in-trip })
    )
    
    (ok true)
  )
)

;; Public function to complete trip (vehicle owner only)
(define-public (complete-trip (trip-id uint) (final-distance uint) (trip-notes (string-ascii 256)))
  (let
    (
      (caller tx-sender)
      (trip-data (unwrap! (map-get? trips { trip-id: trip-id }) err-trip-not-found))
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id trip-data) }) err-vehicle-not-found))
      (final-fare (* final-distance (var-get base-fare-per-km)))
      (platform-fee (/ (* final-fare (var-get platform-fee-percent)) u100))
      (vehicle-earnings (- final-fare platform-fee))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (is-eq (get status trip-data) trip-in-progress) err-invalid-trip-state)
    (asserts! (> final-distance u0) err-invalid-distance)
    
    ;; Update trip with completion details
    (map-set trips
      { trip-id: trip-id }
      (merge trip-data {
        end-time: (some block-height),
        distance-km: final-distance,
        total-fare: final-fare,
        status: trip-completed,
        trip-notes: trip-notes
      })
    )
    
    ;; Update vehicle status and earnings
    (map-set vehicles
      { vehicle-id: (get vehicle-id trip-data) }
      (merge vehicle-data {
        status: vehicle-available,
        total-trips: (+ (get total-trips vehicle-data) u1),
        total-earnings: (+ (get total-earnings vehicle-data) vehicle-earnings)
      })
    )
    
    ;; Update passenger stats
    (let
      (
        (passenger-data (unwrap! (map-get? passengers { passenger: (get passenger trip-data) }) err-passenger-not-registered))
      )
      (map-set passengers
        { passenger: (get passenger trip-data) }
        (merge passenger-data {
          total-trips: (+ (get total-trips passenger-data) u1),
          total-spent: (+ (get total-spent passenger-data) final-fare)
        })
      )
    )
    
    ;; Update global stats
    (var-set total-distance-km (+ (var-get total-distance-km) final-distance))
    (var-set total-revenue (+ (var-get total-revenue) final-fare))
    
    (ok final-fare)
  )
)

;; Public function to cancel trip
(define-public (cancel-trip (trip-id uint))
  (let
    (
      (caller tx-sender)
      (trip-data (unwrap! (map-get? trips { trip-id: trip-id }) err-trip-not-found))
    )
    (asserts! (or
                (is-eq caller (get passenger trip-data))
                (and
                  (> (get vehicle-id trip-data) u0)
                  (let
                    (
                      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id trip-data) }) err-vehicle-not-found))
                    )
                    (is-eq caller (get owner vehicle-data))
                  )
                )
                (is-eq caller (var-get contract-owner)))
              err-not-authorized)
    (asserts! (< (get status trip-data) trip-completed) err-invalid-trip-state)
    
    ;; Update trip status
    (map-set trips
      { trip-id: trip-id }
      (merge trip-data { status: trip-cancelled })
    )
    
    ;; If vehicle was assigned, make it available again
    (if (> (get vehicle-id trip-data) u0)
      (let
        (
          (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id trip-data) }) err-vehicle-not-found))
        )
        (map-set vehicles
          { vehicle-id: (get vehicle-id trip-data) }
          (merge vehicle-data { status: vehicle-available })
        )
        true
      )
      true
    )
    
    (ok true)
  )
)

;; Public function to rate trip (passenger or vehicle owner)
(define-public (rate-trip (trip-id uint) (rating uint) (is-passenger-rating bool))
  (let
    (
      (caller tx-sender)
      (trip-data (unwrap! (map-get? trips { trip-id: trip-id }) err-trip-not-found))
    )
    (asserts! (is-eq (get status trip-data) trip-completed) err-invalid-trip-state)
    (asserts! (<= rating u5) (err u318))
    (asserts! (>= rating u1) (err u319))
    
    (if is-passenger-rating
      ;; Passenger rating the vehicle
      (begin
        (asserts! (is-eq caller (get passenger trip-data)) err-not-authorized)
        (asserts! (is-none (get passenger-rating trip-data)) (err u320))
        (map-set trips
          { trip-id: trip-id }
          (merge trip-data { passenger-rating: (some rating) })
        )
      )
      ;; Vehicle owner rating the passenger
      (let
        (
          (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id trip-data) }) err-vehicle-not-found))
        )
        (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
        (asserts! (is-none (get vehicle-rating trip-data)) (err u321))
        (map-set trips
          { trip-id: trip-id }
          (merge trip-data { vehicle-rating: (some rating) })
        )
      )
    )
    
    (ok true)
  )
)

;; Private function to calculate distance (simplified)
(define-private (calculate-distance (lat1 int) (lng1 int) (lat2 int) (lng2 int))
  ;; Simplified distance calculation - in production would use proper geolocation
  (let
    (
      (lat-diff (if (> lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
      (lng-diff (if (> lng1 lng2) (- lng1 lng2) (- lng2 lng1)))
      (total-diff (+ lat-diff lng-diff))
    )
    ;; Convert to approximate km (very simplified) - ensure we work with uints
    (if (> total-diff 0)
      (/ (to-uint total-diff) u100000)
      u1) ;; Minimum 1km distance
  )
)

;; Read-only function to get trip details
(define-read-only (get-trip (trip-id uint))
  (map-get? trips { trip-id: trip-id })
)

;; Read-only function to get vehicle details
(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Read-only function to get passenger details
(define-read-only (get-passenger (passenger principal))
  (map-get? passengers { passenger: passenger })
)

;; Read-only function to get fleet statistics
(define-read-only (get-fleet-stats)
  {
    total-trips: (var-get total-trips),
    total-passengers: (var-get total-passengers),
    total-vehicles: (var-get total-vehicles),
    total-distance-km: (var-get total-distance-km),
    total-revenue: (var-get total-revenue),
    base-fare-per-km: (var-get base-fare-per-km)
  }
)

;; Read-only function to get vehicle owner info
(define-read-only (get-vehicle-owner (owner principal))
  (map-get? vehicle-owners { owner: owner })
)

;; Admin function to update pricing
(define-public (set-base-fare (new-fare uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (asserts! (> new-fare u0) (err u322))
    (var-set base-fare-per-km new-fare)
    (ok new-fare)
  )
)

;; Admin function to set platform fee
(define-public (set-platform-fee (new-fee-percent uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (asserts! (<= new-fee-percent u50) (err u323)) ;; Max 50% fee
    (var-set platform-fee-percent new-fee-percent)
    (ok new-fee-percent)
  )
)

;; Admin function to update contract owner
(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) err-owner-only)
    (var-set contract-owner new-owner)
    (ok new-owner)
  )
)


;; title: trip-coordinator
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

