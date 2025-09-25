(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-reading (err u102))
(define-constant err-equipment-offline (err u103))
(define-constant err-unauthorized-access (err u104))

(define-map consumption-monitoring
  { facility-id: uint, timestamp: uint }
  {
    electricity-kwh: uint,
    gas-therms: uint,
    water-gallons: uint,
    peak-demand-kw: uint,
    baseline-consumption: uint
  }
)

(define-map equipment-control
  { equipment-id: uint }
  {
    facility-id: uint,
    equipment-type: (string-ascii 50),
    status: (string-ascii 20),
    power-setting: uint,
    efficiency-rating: uint,
    last-maintenance: uint,
    operator: principal
  }
)

(define-map efficiency-analysis
  { analysis-id: uint }
  {
    facility-id: uint,
    period-start: uint,
    period-end: uint,
    total-consumption: uint,
    efficiency-score: uint,
    cost-savings: uint,
    recommendations: (string-ascii 200)
  }
)

(define-map cost-management
  { cost-id: uint }
  {
    facility-id: uint,
    billing-period: uint,
    electricity-cost: uint,
    gas-cost: uint,
    water-cost: uint,
    demand-charges: uint,
    total-cost: uint
  }
)

(define-map facility-profiles
  { facility-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    location: (string-ascii 100),
    square-footage: uint,
    building-type: (string-ascii 30),
    active: bool
  }
)

(define-data-var next-facility-id uint u1)
(define-data-var next-equipment-id uint u1)
(define-data-var next-analysis-id uint u1)
(define-data-var next-cost-id uint u1)

(define-public (register-facility (name (string-ascii 100)) (location (string-ascii 100)) (square-footage uint) (building-type (string-ascii 30)))
  (let ((facility-id (var-get next-facility-id)))
    (begin
      (map-set facility-profiles
        { facility-id: facility-id }
        {
          owner: tx-sender,
          name: name,
          location: location,
          square-footage: square-footage,
          building-type: building-type,
          active: true
        }
      )
      (var-set next-facility-id (+ facility-id u1))
      (ok facility-id)
    )
  )
)

(define-public (record-consumption (facility-id uint) (electricity-kwh uint) (gas-therms uint) (water-gallons uint) (peak-demand-kw uint) (baseline-consumption uint))
  (ok (map-set consumption-monitoring
    { facility-id: facility-id, timestamp: stacks-block-height }
    {
      electricity-kwh: electricity-kwh,
      gas-therms: gas-therms,
      water-gallons: water-gallons,
      peak-demand-kw: peak-demand-kw,
      baseline-consumption: baseline-consumption
    }
  ))
)

(define-public (register-equipment (facility-id uint) (equipment-type (string-ascii 50)) (power-setting uint) (efficiency-rating uint))
  (let ((equipment-id (var-get next-equipment-id)))
    (begin
      (map-set equipment-control
        { equipment-id: equipment-id }
        {
          facility-id: facility-id,
          equipment-type: equipment-type,
          status: "online",
          power-setting: power-setting,
          efficiency-rating: efficiency-rating,
          last-maintenance: stacks-block-height,
          operator: tx-sender
        }
      )
      (var-set next-equipment-id (+ equipment-id u1))
      (ok equipment-id)
    )
  )
)

(define-public (control-equipment (equipment-id uint) (new-power-setting uint) (new-status (string-ascii 20)))
  (let ((equipment (map-get? equipment-control { equipment-id: equipment-id })))
    (match equipment
      equipment-data
      (if (is-eq tx-sender (get operator equipment-data))
        (begin
          (map-set equipment-control
            { equipment-id: equipment-id }
            (merge equipment-data {
              power-setting: new-power-setting,
              status: new-status
            })
          )
          (ok true)
        )
        err-unauthorized-access
      )
      err-not-found
    )
  )
)

(define-public (generate-efficiency-analysis (facility-id uint) (period-start uint) (period-end uint) (total-consumption uint) (cost-savings uint) (recommendations (string-ascii 200)))
  (if (is-eq tx-sender contract-owner)
    (let 
      (
        (analysis-id (var-get next-analysis-id))
        (efficiency-score (if (> total-consumption u0) (/ (* cost-savings u100) total-consumption) u0))
      )
      (begin
        (map-set efficiency-analysis
          { analysis-id: analysis-id }
          {
            facility-id: facility-id,
            period-start: period-start,
            period-end: period-end,
            total-consumption: total-consumption,
            efficiency-score: efficiency-score,
            cost-savings: cost-savings,
            recommendations: recommendations
          }
        )
        (var-set next-analysis-id (+ analysis-id u1))
        (ok analysis-id)
      )
    )
    err-owner-only
  )
)

(define-public (record-costs (facility-id uint) (billing-period uint) (electricity-cost uint) (gas-cost uint) (water-cost uint) (demand-charges uint))
  (let 
    (
      (cost-id (var-get next-cost-id))
      (total-cost (+ electricity-cost (+ gas-cost (+ water-cost demand-charges))))
    )
    (begin
      (map-set cost-management
        { cost-id: cost-id }
        {
          facility-id: facility-id,
          billing-period: billing-period,
          electricity-cost: electricity-cost,
          gas-cost: gas-cost,
          water-cost: water-cost,
          demand-charges: demand-charges,
          total-cost: total-cost
        }
      )
      (var-set next-cost-id (+ cost-id u1))
      (ok cost-id)
    )
  )
)

(define-public (update-equipment-maintenance (equipment-id uint))
  (let ((equipment (map-get? equipment-control { equipment-id: equipment-id })))
    (match equipment
      equipment-data
      (if (is-eq tx-sender (get operator equipment-data))
        (begin
          (map-set equipment-control
            { equipment-id: equipment-id }
            (merge equipment-data { last-maintenance: stacks-block-height })
          )
          (ok true)
        )
        err-unauthorized-access
      )
      err-not-found
    )
  )
)

(define-read-only (get-consumption-data (facility-id uint) (timestamp uint))
  (map-get? consumption-monitoring { facility-id: facility-id, timestamp: timestamp })
)

(define-read-only (get-equipment-status (equipment-id uint))
  (map-get? equipment-control { equipment-id: equipment-id })
)

(define-read-only (get-efficiency-analysis (analysis-id uint))
  (map-get? efficiency-analysis { analysis-id: analysis-id })
)

(define-read-only (get-cost-data (cost-id uint))
  (map-get? cost-management { cost-id: cost-id })
)

(define-read-only (get-facility-profile (facility-id uint))
  (map-get? facility-profiles { facility-id: facility-id })
)

