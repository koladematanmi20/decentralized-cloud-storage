;; Decentralized Cloud Storage Network
;; Manage storage allocations, verify data integrity, and distribute storage rewards
;; Distributed cloud storage with token incentives for storage providers

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NODE-NOT-FOUND (err u101))
(define-constant ERR-FILE-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-STORAGE (err u103))
(define-constant ERR-INVALID-PARAMETERS (err u104))
(define-constant ERR-NODE-EXISTS (err u105))
(define-constant ERR-INSUFFICIENT-FUNDS (err u106))
(define-constant ERR-ACCESS-DENIED (err u107))
(define-constant ERR-INTEGRITY-FAILED (err u108))

;; Node status constants
(define-constant NODE-ACTIVE u1)
(define-constant NODE-INACTIVE u2)
(define-constant NODE-SUSPENDED u3)

;; File status constants
(define-constant FILE-ACTIVE u1)
(define-constant FILE-DELETED u2)
(define-constant FILE-CORRUPTED u3)

;; data maps and vars
;; Storage node registry
(define-map storage-nodes
  { node-id: principal }
  {
    operator: principal,
    storage-capacity: uint,
    used-storage: uint,
    reputation-score: uint,
    uptime-score: uint,
    total-files: uint,
    earnings: uint,
    status: uint,
    registered-at: uint,
    last-ping: uint,
    location: (string-ascii 64)
  }
)

;; File metadata registry
(define-map file-registry
  { file-hash: (string-ascii 128) }
  {
    owner: principal,
    file-size: uint,
    upload-date: uint,
    access-count: uint,
    replication-factor: uint,
    storage-cost: uint,
    encryption-key: (string-ascii 256),
    status: uint,
    last-accessed: uint,
    content-type: (string-ascii 64)
  }
)

;; File storage allocation
(define-map file-allocations
  { file-hash: (string-ascii 128), node-id: principal }
  {
    allocated-at: uint,
    verified-at: (optional uint),
    integrity-score: uint,
    access-frequency: uint,
    storage-reward: uint
  }
)

;; User storage accounts
(define-map user-accounts
  { user: principal }
  {
    total-storage-used: uint,
    total-files: uint,
    storage-credits: uint,
    monthly-spending: uint,
    account-created: uint,
    last-activity: uint
  }
)

;; Reward distribution tracking
(define-map reward-history
  { node-id: principal, period: uint }
  {
    base-reward: uint,
    performance-bonus: uint,
    uptime-bonus: uint,
    integrity-bonus: uint,
    total-reward: uint,
    distributed-at: uint
  }
)

;; Platform statistics
(define-data-var total-nodes uint u0)
(define-data-var total-storage-capacity uint u0)
(define-data-var total-files uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var storage-price-per-gb uint u1000000) ;; 1 STX per GB per month
(define-data-var minimum-replication uint u3)
(define-data-var reward-pool uint u0)

;; private functions
;; Calculate storage rewards based on performance metrics
(define-private (calculate-node-reward
    (node-id principal)
    (storage-provided uint)
    (uptime-score uint)
    (integrity-score uint))
  (let (
    (base-reward (/ (* storage-provided u100) u1000000)) ;; Base reward per GB
    (performance-multiplier (/ uptime-score u100))
    (integrity-multiplier (/ integrity-score u100))
    (total-multiplier (+ performance-multiplier integrity-multiplier))
  )
    (/ (* base-reward total-multiplier) u2)
  )
)

;; Verify node is active and has capacity
(define-private (is-node-available (node-id principal) (required-storage uint))
  (match (map-get? storage-nodes {node-id: node-id})
    node (and
      (is-eq (get status node) NODE-ACTIVE)
      (>= (- (get storage-capacity node) (get used-storage node)) required-storage)
      (> (get reputation-score node) u500)
    )
    false
  )
)

;; Select best nodes for file storage
(define-private (select-storage-nodes (file-size uint) (replication-factor uint))
  ;; Simplified node selection (in production, implement sophisticated algorithm)
  (ok "Selected nodes based on capacity, reputation, and geographic distribution")
)

;; Update node statistics after file operation
(define-private (update-node-stats (node-id principal) (file-size uint) (operation (string-ascii 32)))
  (match (map-get? storage-nodes {node-id: node-id})
    node
    (let (
      (storage-delta (if (is-eq operation "upload") file-size 
                        (if (is-eq operation "delete") (- u0 file-size) u0)))
      (file-delta (if (is-eq operation "upload") u1
                     (if (is-eq operation "delete") (- u0 u1) u0)))
    )
      (map-set storage-nodes
        {node-id: node-id}
        (merge node {
          used-storage: (+ (get used-storage node) storage-delta),
          total-files: (+ (get total-files node) file-delta),
          last-ping: stacks-block-height
        })
      )
    )
    false
  )
)

;; public functions
;; Register as a storage node
(define-public (register-storage-node
    (storage-capacity uint)
    (location (string-ascii 64)))
  (let (
    (node-id tx-sender)
  )
    (asserts! (is-none (map-get? storage-nodes {node-id: node-id})) ERR-NODE-EXISTS)
    (asserts! (> storage-capacity u0) ERR-INVALID-PARAMETERS)
    
    (map-set storage-nodes
      {node-id: node-id}
      {
        operator: node-id,
        storage-capacity: storage-capacity,
        used-storage: u0,
        reputation-score: u750, ;; Starting reputation
        uptime-score: u100,
        total-files: u0,
        earnings: u0,
        status: NODE-ACTIVE,
        registered-at: stacks-block-height,
        last-ping: stacks-block-height,
        location: location
      }
    )
    
    (var-set total-nodes (+ (var-get total-nodes) u1))
    (var-set total-storage-capacity (+ (var-get total-storage-capacity) storage-capacity))
    (ok true)
  )
)

;; Upload a file to the network
(define-public (upload-file
    (file-hash (string-ascii 128))
    (file-size uint)
    (content-type (string-ascii 64))
    (encryption-key (string-ascii 256))
    (replication-factor uint))
  (let (
    (uploader tx-sender)
    (storage-cost (* file-size (var-get storage-price-per-gb)))
    (total-cost (* storage-cost replication-factor))
  )
    (asserts! (is-none (map-get? file-registry {file-hash: file-hash})) ERR-INVALID-PARAMETERS)
    (asserts! (>= replication-factor (var-get minimum-replication)) ERR-INVALID-PARAMETERS)
    (asserts! (>= (stx-get-balance uploader) total-cost) ERR-INSUFFICIENT-FUNDS)
    
    ;; Transfer payment to reward pool
    (try! (stx-transfer? total-cost uploader CONTRACT-OWNER))
    (var-set reward-pool (+ (var-get reward-pool) total-cost))
    
    ;; Create file record
    (map-set file-registry
      {file-hash: file-hash}
      {
        owner: uploader,
        file-size: file-size,
        upload-date: stacks-block-height,
        access-count: u0,
        replication-factor: replication-factor,
        storage-cost: storage-cost,
        encryption-key: encryption-key,
        status: FILE-ACTIVE,
        last-accessed: stacks-block-height,
        content-type: content-type
      }
    )
    
    ;; Update user account
    (let (
      (current-account (default-to 
        {
          total-storage-used: u0,
          total-files: u0,
          storage-credits: u0,
          monthly-spending: u0,
          account-created: stacks-block-height,
          last-activity: stacks-block-height
        }
        (map-get? user-accounts {user: uploader})
      ))
    )
      (map-set user-accounts
        {user: uploader}
        (merge current-account {
          total-storage-used: (+ (get total-storage-used current-account) file-size),
          total-files: (+ (get total-files current-account) u1),
          monthly-spending: (+ (get monthly-spending current-account) total-cost),
          last-activity: stacks-block-height
        })
      )
    )
    
    (var-set total-files (+ (var-get total-files) u1))
    (ok file-hash)
  )
)

;; Retrieve file information
(define-public (retrieve-file (file-hash (string-ascii 128)))
  (let (
    (requester tx-sender)
  )
    (match (map-get? file-registry {file-hash: file-hash})
      file
      (begin
        (asserts! (or (is-eq requester (get owner file)) 
                     (is-eq requester CONTRACT-OWNER)) ERR-ACCESS-DENIED)
        
        ;; Update access statistics
        (map-set file-registry
          {file-hash: file-hash}
          (merge file {
            access-count: (+ (get access-count file) u1),
            last-accessed: stacks-block-height
          })
        )
        
        (ok file)
      )
      ERR-FILE-NOT-FOUND
    )
  )
)

;; Verify data integrity (called by storage nodes)
(define-public (verify-integrity
    (file-hash (string-ascii 128))
    (integrity-proof (string-ascii 256)))
  (let (
    (node-id tx-sender)
  )
    (asserts! (is-some (map-get? storage-nodes {node-id: node-id})) ERR-NODE-NOT-FOUND)
    (asserts! (is-some (map-get? file-registry {file-hash: file-hash})) ERR-FILE-NOT-FOUND)
    
    ;; Simplified integrity verification (in production, implement cryptographic proof)
    (let (
      (integrity-score u95) ;; Simulated integrity score
      (is-valid (> integrity-score u90))
    )
      (if is-valid
          ;; Update allocation record
          (map-set file-allocations
            {file-hash: file-hash, node-id: node-id}
            {
              allocated-at: stacks-block-height,
              verified-at: (some stacks-block-height),
              integrity-score: integrity-score,
              access-frequency: u1,
              storage-reward: u1000000
            }
          )
          false
      )
      
      (ok is-valid)
    )
  )
)

;; Distribute rewards to storage nodes
(define-public (distribute-rewards (period uint))
  (let (
    (distributor tx-sender)
  )
    (asserts! (is-eq distributor CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    ;; Simplified reward distribution (in production, iterate through all active nodes)
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) u1000000))
    (ok true)
  )
)

;; Update node ping (heartbeat)
(define-public (ping-node)
  (let (
    (node-id tx-sender)
  )
    (match (map-get? storage-nodes {node-id: node-id})
      node
      (begin
        (map-set storage-nodes
          {node-id: node-id}
          (merge node {
            last-ping: stacks-block-height,
            uptime-score: (if (< (get uptime-score node) u100) 
                            (+ (get uptime-score node) u1) 
                            u100)
          })
        )
        (ok true)
      )
      ERR-NODE-NOT-FOUND
    )
  )
)

;; Get storage node information
(define-public (get-storage-node (node-id principal))
  (ok (map-get? storage-nodes {node-id: node-id}))
)

;; Get file information
(define-public (get-file-info (file-hash (string-ascii 128)))
  (ok (map-get? file-registry {file-hash: file-hash}))
)

;; Get user account information
(define-public (get-user-account (user principal))
  (ok (map-get? user-accounts {user: user}))
)

;; read only functions
;; Get network statistics
(define-read-only (get-network-stats)
  {
    total-nodes: (var-get total-nodes),
    total-storage-capacity: (var-get total-storage-capacity),
    total-files: (var-get total-files),
    total-rewards-distributed: (var-get total-rewards-distributed),
    reward-pool: (var-get reward-pool)
  }
)

;; Get storage pricing
(define-read-only (get-storage-pricing)
  {
    price-per-gb: (var-get storage-price-per-gb),
    minimum-replication: (var-get minimum-replication)
  }
)

;; Check node availability
(define-read-only (check-node-availability (node-id principal) (required-storage uint))
  (is-node-available node-id required-storage)
)

;; Calculate file storage cost
(define-read-only (calculate-storage-cost (file-size uint) (replication-factor uint))
  (* (* file-size (var-get storage-price-per-gb)) replication-factor)
)
