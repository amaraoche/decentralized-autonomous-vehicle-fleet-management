;; vehicle-registry
;; Autonomous vehicle fleet registry and management contract

;; Constants for error codes
(define-constant err-owner-only (err u400))
(define-constant err-not-authorized (err u401))
(define-constant err-vehicle-not-found (err u402))
(define-constant err-vehicle-already-exists (err u403))
(define-constant err-invalid-vehicle-data (err u404))
(define-constant err-vehicle-not-active (err u405))
(define-constant err-maintenance-not-due (err u406))
(define-constant err-invalid-location (err u407))
(define-constant err-fleet-operator-not-found (err u408))
(define-constant err-vehicle-in-use (err u409))
(define-constant err-insufficient-permissions (err u410))

;; Contract owner
(define-data-var contract-owner principal tx-sender)

;; Vehicle status constants
(define-constant status-available u0)
(define-constant status-in-trip u1)
(define-constant status-maintenance u2)
(define-constant status-offline u3)
(define-constant status-charging u4)
(define-constant status-error u5)

;; Vehicle categories
(define-constant category-sedan u0)
(define-constant category-suv u1)
(define-constant category-luxury u2)
(define-constant category-van u3)
(define-constant category-truck u4)

;; Main vehicle registry
(define-map vehicles
  { vehicle-id: uint }
  {
    owner: principal,
    make: (string-ascii 32),
    model: (string-ascii 32),
    year: uint,
    license-plate: (string-ascii 16),
    vin: (string-ascii 64),
    category: uint,
    capacity: uint,
    current-location-lat: int,
    current-location-lng: int,
    battery-level: uint,
    status: uint,
    is-active: bool,
    registration-block: uint,
    last-maintenance: uint,
    next-maintenance-due: uint,
    total-trips: uint,
    total-distance-km: uint,
    total-earnings: uint,
    efficiency-rating: uint
  }
)

;; Vehicle specifications and capabilities
(define-map vehicle-specs
  { vehicle-id: uint }
  {
    autonomous-level: uint, ;; 0-5 SAE levels
    max-speed: uint,
    range-km: uint,
    charging-time-mins: uint,
    safety-rating: uint,
    comfort-features: (list 10 (string-ascii 32)),
    sensor-types: (list 5 (string-ascii 32)),
    software-version: (string-ascii 16),
    last-update: uint,
    insurance-valid-until: uint,
    certification-expiry: uint
  }
)

;; Vehicle maintenance records
(define-map maintenance-records
  { vehicle-id: uint, record-id: uint }
  {
    maintenance-type: (string-ascii 32),
    description: (string-ascii 256),
    performed-by: principal,
    date-performed: uint,
    cost: uint,
    parts-replaced: (list 5 (string-ascii 64)),
    next-service-km: uint,
    severity: uint
  }
)

;; Fleet operators (companies managing multiple vehicles)
(define-map fleet-operators
  { operator: principal }
  {
    company-name: (string-ascii 64),
    registration-number: (string-ascii 32),
    total-vehicles: uint,
    active-vehicles: uint,
    total-revenue: uint,
    is-verified: bool,
    registration-block: uint,
    contact-info: (string-ascii 128)
  }
)

;; Vehicle-to-operator mapping
(define-map vehicle-operators
  { vehicle-id: uint }
  { operator: principal, assigned-date: uint }
)

;; Performance metrics
(define-map vehicle-performance
  { vehicle-id: uint }
  {
    average-rating: uint,
    total-ratings: uint,
    uptime-percentage: uint,
    fuel-efficiency: uint,
    maintenance-cost-per-km: uint,
    revenue-per-km: uint,
    last-performance-update: uint,
    safety-incidents: uint,
    customer-complaints: uint
  }
)

;; Global counters and statistics
(define-data-var vehicle-counter uint u0)
(define-data-var maintenance-counter uint u0)
(define-data-var total-vehicles uint u0)
(define-data-var active-vehicles uint u0)
(define-data-var total-fleet-operators uint u0)
(define-data-var total-maintenance-cost uint u0)

;; Regional vehicle distribution
(define-map regional-distribution
  { region: (string-ascii 32) }
  {
    vehicle-count: uint,
    active-count: uint,
    average-utilization: uint
  }
)

;; Vehicle availability scheduling
(define-map availability-schedule
  { vehicle-id: uint, date: uint }
  {
    available-from: uint,
    available-until: uint,
    is-available: bool,
    scheduled-maintenance: bool
  }
)

;; Public function to register a new vehicle
(define-public (register-vehicle
    (make (string-ascii 32))
    (model (string-ascii 32))
    (year uint)
    (license-plate (string-ascii 16))
    (vin (string-ascii 64))
    (category uint)
    (capacity uint)
    (initial-lat int)
    (initial-lng int)
    (autonomous-level uint)
  )
  (let
    (
      (caller tx-sender)
      (vehicle-id (+ (var-get vehicle-counter) u1))
    )
    (asserts! (> (len make) u0) err-invalid-vehicle-data)
    (asserts! (> (len model) u0) err-invalid-vehicle-data)
    (asserts! (> year u1900) err-invalid-vehicle-data)
    (asserts! (> (len license-plate) u0) err-invalid-vehicle-data)
    (asserts! (> (len vin) u0) err-invalid-vehicle-data)
    (asserts! (<= category u4) err-invalid-vehicle-data)
    (asserts! (> capacity u0) err-invalid-vehicle-data)
    (asserts! (<= autonomous-level u5) err-invalid-vehicle-data)
    
    ;; Register main vehicle data
    (map-set vehicles
      { vehicle-id: vehicle-id }
      {
        owner: caller,
        make: make,
        model: model,
        year: year,
        license-plate: license-plate,
        vin: vin,
        category: category,
        capacity: capacity,
        current-location-lat: initial-lat,
        current-location-lng: initial-lng,
        battery-level: u100,
        status: status-offline,
        is-active: false,
        registration-block: block-height,
        last-maintenance: block-height,
        next-maintenance-due: (+ block-height u5000), ;; 5000 blocks ~ 1 month
        total-trips: u0,
        total-distance-km: u0,
        total-earnings: u0,
        efficiency-rating: u0
      }
    )
    
    ;; Initialize vehicle specifications
    (map-set vehicle-specs
      { vehicle-id: vehicle-id }
      {
        autonomous-level: autonomous-level,
        max-speed: u120, ;; Default 120 km/h
        range-km: u400, ;; Default 400 km range
        charging-time-mins: u60, ;; Default 60 minutes
        safety-rating: u0,
        comfort-features: (list),
        sensor-types: (list),
        software-version: "v1.0.0",
        last-update: block-height,
        insurance-valid-until: (+ block-height u26280), ;; ~6 months
        certification-expiry: (+ block-height u52560) ;; ~1 year
      }
    )
    
    ;; Initialize performance tracking
    (map-set vehicle-performance
      { vehicle-id: vehicle-id }
      {
        average-rating: u0,
        total-ratings: u0,
        uptime-percentage: u100,
        fuel-efficiency: u0,
        maintenance-cost-per-km: u0,
        revenue-per-km: u0,
        last-performance-update: block-height,
        safety-incidents: u0,
        customer-complaints: u0
      }
    )
    
    ;; Update counters
    (var-set vehicle-counter vehicle-id)
    (var-set total-vehicles (+ (var-get total-vehicles) u1))
    
    (ok vehicle-id)
  )
)

;; Public function to activate vehicle (owner only)
(define-public (activate-vehicle (vehicle-id uint))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (not (get is-active vehicle-data)) (err u411))
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data {
        is-active: true,
        status: status-available
      })
    )
    
    (var-set active-vehicles (+ (var-get active-vehicles) u1))
    (ok true)
  )
)

;; Public function to update vehicle location (owner only)
(define-public (update-location (vehicle-id uint) (new-lat int) (new-lng int))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (get is-active vehicle-data) err-vehicle-not-active)
    (asserts! (and (>= new-lat -90000000) (<= new-lat 90000000)) err-invalid-location)
    (asserts! (and (>= new-lng -180000000) (<= new-lng 180000000)) err-invalid-location)
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data {
        current-location-lat: new-lat,
        current-location-lng: new-lng
      })
    )
    
    (ok true)
  )
)

;; Public function to update vehicle status (owner only)
(define-public (update-status (vehicle-id uint) (new-status uint))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (get is-active vehicle-data) err-vehicle-not-active)
    (asserts! (<= new-status u5) (err u412))
    
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data { status: new-status })
    )
    
    (ok true)
  )
)

;; Public function to record maintenance (owner or authorized mechanic)
(define-public (record-maintenance
    (vehicle-id uint)
    (maintenance-type (string-ascii 32))
    (description (string-ascii 256))
    (cost uint)
    (parts-replaced (list 5 (string-ascii 64)))
    (next-service-km uint)
    (severity uint)
  )
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
      (record-id (+ (var-get maintenance-counter) u1))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (> (len maintenance-type) u0) err-invalid-vehicle-data)
    (asserts! (<= severity u5) err-invalid-vehicle-data)
    
    ;; Record maintenance entry
    (map-set maintenance-records
      { vehicle-id: vehicle-id, record-id: record-id }
      {
        maintenance-type: maintenance-type,
        description: description,
        performed-by: caller,
        date-performed: block-height,
        cost: cost,
        parts-replaced: parts-replaced,
        next-service-km: next-service-km,
        severity: severity
      }
    )
    
    ;; Update vehicle maintenance info
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data {
        last-maintenance: block-height,
        next-maintenance-due: (+ block-height u5000), ;; Next maintenance in 5000 blocks
        status: (if (>= severity u3) status-maintenance status-available)
      })
    )
    
    ;; Update global maintenance cost
    (var-set maintenance-counter record-id)
    (var-set total-maintenance-cost (+ (var-get total-maintenance-cost) cost))
    
    (ok record-id)
  )
)

;; Public function to register as fleet operator
(define-public (register-fleet-operator
    (company-name (string-ascii 64))
    (registration-number (string-ascii 32))
    (contact-info (string-ascii 128))
  )
  (let
    (
      (caller tx-sender)
      (existing-operator (map-get? fleet-operators { operator: caller }))
    )
    (asserts! (is-none existing-operator) (err u413))
    (asserts! (> (len company-name) u0) err-invalid-vehicle-data)
    (asserts! (> (len registration-number) u0) err-invalid-vehicle-data)
    
    (map-set fleet-operators
      { operator: caller }
      {
        company-name: company-name,
        registration-number: registration-number,
        total-vehicles: u0,
        active-vehicles: u0,
        total-revenue: u0,
        is-verified: false,
        registration-block: block-height,
        contact-info: contact-info
      }
    )
    
    (var-set total-fleet-operators (+ (var-get total-fleet-operators) u1))
    (ok true)
  )
)

;; Public function to assign vehicle to fleet operator (vehicle owner only)
(define-public (assign-to-fleet (vehicle-id uint) (operator principal))
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
      (operator-data (unwrap! (map-get? fleet-operators { operator: operator }) err-fleet-operator-not-found))
    )
    (asserts! (is-eq caller (get owner vehicle-data)) err-not-authorized)
    (asserts! (get is-active vehicle-data) err-vehicle-not-active)
    
    ;; Assign vehicle to operator
    (map-set vehicle-operators
      { vehicle-id: vehicle-id }
      { operator: operator, assigned-date: block-height }
    )
    
    ;; Update operator vehicle count
    (map-set fleet-operators
      { operator: operator }
      (merge operator-data {
        total-vehicles: (+ (get total-vehicles operator-data) u1),
        active-vehicles: (+ (get active-vehicles operator-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Public function to update vehicle performance metrics (system or operator)
(define-public (update-performance
    (vehicle-id uint)
    (new-rating uint)
    (uptime-percentage uint)
    (revenue-earned uint)
    (distance-traveled uint)
  )
  (let
    (
      (caller tx-sender)
      (vehicle-data (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-vehicle-not-found))
      (performance-data (unwrap! (map-get? vehicle-performance { vehicle-id: vehicle-id }) err-vehicle-not-found))
    )
    (asserts! (or
                (is-eq caller (get owner vehicle-data))
                (is-eq caller (var-get contract-owner))
                (is-some (map-get? vehicle-operators { vehicle-id: vehicle-id })))
              err-not-authorized)
    (asserts! (<= new-rating u5) (err u414))
    (asserts! (<= uptime-percentage u100) (err u415))
    
    ;; Update performance metrics
    (let
      (
        (total-ratings (get total-ratings performance-data))
        (current-avg (get average-rating performance-data))
        (new-total-ratings (+ total-ratings u1))
        (new-avg (/ (+ (* current-avg total-ratings) new-rating) new-total-ratings))
      )
      (map-set vehicle-performance
        { vehicle-id: vehicle-id }
        (merge performance-data {
          average-rating: new-avg,
          total-ratings: new-total-ratings,
          uptime-percentage: uptime-percentage,
          revenue-per-km: (if (> distance-traveled u0) (/ revenue-earned distance-traveled) u0),
          last-performance-update: block-height
        })
      )
    )
    
    ;; Update vehicle totals
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-data {
        total-earnings: (+ (get total-earnings vehicle-data) revenue-earned),
        total-distance-km: (+ (get total-distance-km vehicle-data) distance-traveled),
        total-trips: (+ (get total-trips vehicle-data) u1)
      })
    )
    
    (ok true)
  )
)

;; Read-only function to get vehicle details
(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

;; Read-only function to get vehicle specifications
(define-read-only (get-vehicle-specs (vehicle-id uint))
  (map-get? vehicle-specs { vehicle-id: vehicle-id })
)

;; Read-only function to get vehicle performance
(define-read-only (get-vehicle-performance (vehicle-id uint))
  (map-get? vehicle-performance { vehicle-id: vehicle-id })
)

;; Read-only function to get maintenance record
(define-read-only (get-maintenance-record (vehicle-id uint) (record-id uint))
  (map-get? maintenance-records { vehicle-id: vehicle-id, record-id: record-id })
)

;; Read-only function to get fleet operator info
(define-read-only (get-fleet-operator (operator principal))
  (map-get? fleet-operators { operator: operator })
)

;; Read-only function to get registry statistics
(define-read-only (get-registry-stats)
  {
    total-vehicles: (var-get total-vehicles),
    active-vehicles: (var-get active-vehicles),
    total-fleet-operators: (var-get total-fleet-operators),
    total-maintenance-cost: (var-get total-maintenance-cost)
  }
)

;; Read-only function to check if vehicle needs maintenance
(define-read-only (needs-maintenance (vehicle-id uint))
  (match (map-get? vehicles { vehicle-id: vehicle-id })
    vehicle-data
      (>= block-height (get next-maintenance-due vehicle-data))
    false
  )
)

;; Admin function to verify fleet operator
(define-public (verify-fleet-operator (operator principal))
  (let
    (
      (caller tx-sender)
      (operator-data (unwrap! (map-get? fleet-operators { operator: operator }) err-fleet-operator-not-found))
    )
    (asserts! (is-eq caller (var-get contract-owner)) err-owner-only)
    
    (map-set fleet-operators
      { operator: operator }
      (merge operator-data { is-verified: true })
    )
    
    (ok true)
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


;; title: vehicle-registry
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

