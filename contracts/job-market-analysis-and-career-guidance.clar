;; Job Market Analysis and Career Guidance Smart Contract
;; Competency-Based Hiring Platform
;; SPDX-License-Identifier: MIT

;; =============================================================================
;; CONSTANTS AND ERROR CODES
;; =============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_ALREADY_EXISTS (err u301))
(define-constant ERR_NOT_FOUND (err u302))
(define-constant ERR_INVALID_INPUT (err u303))
(define-constant ERR_INSUFFICIENT_DATA (err u304))
(define-constant ERR_EXPIRED_LISTING (err u305))
(define-constant ERR_INVALID_SCORE (err u306))
(define-constant ERR_DUPLICATE_SKILL (err u307))
(define-constant ERR_SALARY_RANGE_INVALID (err u308))

;; Market analysis constants
(define-constant MIN_SALARY u30000)
(define-constant MAX_SALARY u500000)
(define-constant MIN_EXPERIENCE_YEARS u0)
(define-constant MAX_EXPERIENCE_YEARS u30)
(define-constant SKILL_DEMAND_THRESHOLD u10)
(define-constant TREND_ANALYSIS_PERIOD u4320) ;; ~30 days in blocks

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

(define-data-var job-posting-counter uint u0)
(define-data-var skill-demand-counter uint u0)
(define-data-var career-path-counter uint u0)
(define-data-var market-analysis-counter uint u0)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Job market postings and trends
(define-map job-postings
    { job-id: uint }
    {
        employer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        required-skills: (list 10 (string-ascii 50)),
        experience-level: (string-ascii 20), ;; "entry", "mid", "senior", "executive"
        location: (string-ascii 100),
        remote-allowed: bool,
        salary-min: uint,
        salary-max: uint,
        posting-date: uint,
        expiry-date: uint,
        industry: (string-ascii 50),
        active: bool,
        filled: bool
    }
)

;; Skill demand tracking
(define-map skill-demand-metrics
    { skill-name: (string-ascii 50), period: uint }
    {
        total-postings: uint,
        avg-salary: uint,
        min-salary: uint,
        max-salary: uint,
        demand-score: uint, ;; 1-100 scale
        growth-rate: int, ;; Can be negative for declining demand
        top-industries: (list 5 (string-ascii 50)),
        experience-distribution: (list 4 uint) ;; [entry, mid, senior, executive]
    }
)

;; Career path recommendations
(define-map career-paths
    { path-id: uint }
    {
        current-role: (string-ascii 100),
        target-role: (string-ascii 100),
        required-skills: (list 10 (string-ascii 50)),
        recommended-courses: (list 5 (string-ascii 100)),
        estimated-timeline: uint, ;; in months
        salary-progression: (list 3 uint), ;; [current, mid-point, target]
        industry-focus: (string-ascii 50),
        difficulty-level: uint, ;; 1-10 scale
        success-rate: uint, ;; Percentage of people who completed this path
        created-by: principal
    }
)

;; Market analysis reports
(define-map market-reports
    { report-id: uint }
    {
        report-type: (string-ascii 30), ;; "industry", "skill", "salary", "geographic"
        focus-area: (string-ascii 100),
        analysis-period: uint,
        key-findings: (string-ascii 500),
        data-points: uint,
        confidence-score: uint,
        created-date: uint,
        analyst: principal,
        public: bool
    }
)

;; Salary benchmarking
(define-map salary-benchmarks
    { role: (string-ascii 100), location: (string-ascii 50), experience: (string-ascii 20) }
    {
        median-salary: uint,
        percentile-25: uint,
        percentile-75: uint,
        percentile-90: uint,
        sample-size: uint,
        last-updated: uint,
        industry-premiums: (list 5 { industry: (string-ascii 50), premium: int })
    }
)

;; Industry trends
(define-map industry-trends
    { industry: (string-ascii 50), year: uint }
    {
        growth-rate: int,
        job-openings: uint,
        avg-salary: uint,
        hot-skills: (list 10 (string-ascii 50)),
        emerging-roles: (list 5 (string-ascii 100)),
        market-cap: uint,
        innovation-index: uint
    }
)

;; Personal career guidance profiles
(define-map career-profiles
    { user: principal }
    {
        current-skills: (list 20 (string-ascii 50)),
        skill-proficiency: (list 20 uint), ;; Corresponding proficiency scores
        experience-years: uint,
        current-role: (string-ascii 100),
        target-roles: (list 5 (string-ascii 100)),
        preferred-industries: (list 3 (string-ascii 50)),
        location-preference: (string-ascii 100),
        remote-preference: bool,
        salary-expectation: uint,
        last-updated: uint
    }
)

;; =============================================================================
;; PUBLIC FUNCTIONS - JOB POSTING AND MARKET DATA
;; =============================================================================

;; Create a new job posting
(define-public (create-job-posting 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (required-skills (list 10 (string-ascii 50)))
    (experience-level (string-ascii 20))
    (location (string-ascii 100))
    (remote-allowed bool)
    (salary-min uint)
    (salary-max uint)
    (industry (string-ascii 50))
    (duration-days uint)
    )
    (let ((job-id (+ (var-get job-posting-counter) u1)))
        (asserts! (and (> (len title) u0) (<= (len title) u100)) ERR_INVALID_INPUT)
        (asserts! (and (> (len description) u0) (<= (len description) u500)) ERR_INVALID_INPUT)
        (asserts! (and (>= salary-min MIN_SALARY) (<= salary-max MAX_SALARY)) ERR_SALARY_RANGE_INVALID)
        (asserts! (<= salary-min salary-max) ERR_SALARY_RANGE_INVALID)
        (asserts! (> duration-days u0) ERR_INVALID_INPUT)
        
        ;; Create job posting
        (map-set job-postings
            { job-id: job-id }
            {
                employer: tx-sender,
                title: title,
                description: description,
                required-skills: required-skills,
                experience-level: experience-level,
                location: location,
                remote-allowed: remote-allowed,
                salary-min: salary-min,
                salary-max: salary-max,
                posting-date: block-height,
                expiry-date: (+ block-height (* duration-days u144)),
                industry: industry,
                active: true,
                filled: false
            }
        )
        
        ;; Update counter
        (var-set job-posting-counter job-id)
        
        ;; Update skill demand metrics for each required skill
        (map update-skill-demand-metric required-skills)
        
        (ok job-id)
    )
)

;; Update skill demand metrics (internal helper)
(define-private (update-skill-demand-metric (skill (string-ascii 50)))
    (let 
        (
            (current-period (/ block-height TREND_ANALYSIS_PERIOD))
            (existing-metrics (default-to 
                {
                    total-postings: u0,
                    avg-salary: u0,
                    min-salary: MAX_SALARY,
                    max-salary: MIN_SALARY,
                    demand-score: u1,
                    growth-rate: 0,
                    top-industries: (list),
                    experience-distribution: (list u0 u0 u0 u0)
                }
                (map-get? skill-demand-metrics { skill-name: skill, period: current-period })
            ))
        )
        (map-set skill-demand-metrics
            { skill-name: skill, period: current-period }
            (merge existing-metrics { total-postings: (+ (get total-postings existing-metrics) u1) })
        )
        true
    )
)

;; Mark job as filled
(define-public (mark-job-filled (job-id uint))
    (let ((job-posting (unwrap! (map-get? job-postings { job-id: job-id }) ERR_NOT_FOUND)))
        (asserts! (is-eq tx-sender (get employer job-posting)) ERR_NOT_AUTHORIZED)
        (asserts! (get active job-posting) ERR_EXPIRED_LISTING)
        
        (map-set job-postings
            { job-id: job-id }
            (merge job-posting { filled: true, active: false })
        )
        
        (ok true)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - CAREER GUIDANCE
;; =============================================================================

;; Create career profile
(define-public (create-career-profile 
    (current-skills (list 20 (string-ascii 50)))
    (skill-proficiency (list 20 uint))
    (experience-years uint)
    (current-role (string-ascii 100))
    (target-roles (list 5 (string-ascii 100)))
    (preferred-industries (list 3 (string-ascii 50)))
    (location-preference (string-ascii 100))
    (remote-preference bool)
    (salary-expectation uint)
    )
    (begin
        (asserts! (and (>= experience-years MIN_EXPERIENCE_YEARS) (<= experience-years MAX_EXPERIENCE_YEARS)) ERR_INVALID_INPUT)
        (asserts! (>= salary-expectation MIN_SALARY) ERR_SALARY_RANGE_INVALID)
        (asserts! (is-eq (len current-skills) (len skill-proficiency)) ERR_INVALID_INPUT)
        
        ;; Validate proficiency scores
        (asserts! (fold validate-proficiency-score skill-proficiency true) ERR_INVALID_SCORE)
        
        (map-set career-profiles
            { user: tx-sender }
            {
                current-skills: current-skills,
                skill-proficiency: skill-proficiency,
                experience-years: experience-years,
                current-role: current-role,
                target-roles: target-roles,
                preferred-industries: preferred-industries,
                location-preference: location-preference,
                remote-preference: remote-preference,
                salary-expectation: salary-expectation,
                last-updated: block-height
            }
        )
        
        (ok true)
    )
)

;; Helper function to validate proficiency scores
(define-private (validate-proficiency-score (score uint) (acc bool))
    (and acc (and (>= score u0) (<= score u100)))
)

;; Create career path recommendation
(define-public (create-career-path 
    (current-role (string-ascii 100))
    (target-role (string-ascii 100))
    (required-skills (list 10 (string-ascii 50)))
    (recommended-courses (list 5 (string-ascii 100)))
    (estimated-timeline uint)
    (salary-progression (list 3 uint))
    (industry-focus (string-ascii 50))
    (difficulty-level uint)
    )
    (let ((path-id (+ (var-get career-path-counter) u1)))
        (asserts! (and (> (len current-role) u0) (> (len target-role) u0)) ERR_INVALID_INPUT)
        (asserts! (and (>= difficulty-level u1) (<= difficulty-level u10)) ERR_INVALID_SCORE)
        (asserts! (> estimated-timeline u0) ERR_INVALID_INPUT)
        
        (map-set career-paths
            { path-id: path-id }
            {
                current-role: current-role,
                target-role: target-role,
                required-skills: required-skills,
                recommended-courses: recommended-courses,
                estimated-timeline: estimated-timeline,
                salary-progression: salary-progression,
                industry-focus: industry-focus,
                difficulty-level: difficulty-level,
                success-rate: u0,
                created-by: tx-sender
            }
        )
        
        (var-set career-path-counter path-id)
        (ok path-id)
    )
)

;; =============================================================================
;; PUBLIC FUNCTIONS - MARKET ANALYSIS
;; =============================================================================

;; Create market analysis report
(define-public (create-market-report 
    (report-type (string-ascii 30))
    (focus-area (string-ascii 100))
    (key-findings (string-ascii 500))
    (data-points uint)
    (confidence-score uint)
    (public-report bool)
    )
    (let ((report-id (+ (var-get market-analysis-counter) u1)))
        (asserts! (and (>= confidence-score u0) (<= confidence-score u100)) ERR_INVALID_SCORE)
        (asserts! (> data-points u0) ERR_INSUFFICIENT_DATA)
        
        (map-set market-reports
            { report-id: report-id }
            {
                report-type: report-type,
                focus-area: focus-area,
                analysis-period: TREND_ANALYSIS_PERIOD,
                key-findings: key-findings,
                data-points: data-points,
                confidence-score: confidence-score,
                created-date: block-height,
                analyst: tx-sender,
                public: public-report
            }
        )
        
        (var-set market-analysis-counter report-id)
        (ok report-id)
    )
)

;; Update salary benchmarks
(define-public (update-salary-benchmark 
    (role (string-ascii 100))
    (location (string-ascii 50))
    (experience (string-ascii 20))
    (median-salary uint)
    (percentile-25 uint)
    (percentile-75 uint)
    (percentile-90 uint)
    (sample-size uint)
    )
    (begin
        (asserts! (and (>= median-salary MIN_SALARY) (<= median-salary MAX_SALARY)) ERR_SALARY_RANGE_INVALID)
        (asserts! (>= sample-size u10) ERR_INSUFFICIENT_DATA)
        (asserts! (<= percentile-25 median-salary) ERR_SALARY_RANGE_INVALID)
        (asserts! (<= median-salary percentile-75) ERR_SALARY_RANGE_INVALID)
        (asserts! (<= percentile-75 percentile-90) ERR_SALARY_RANGE_INVALID)
        
        (map-set salary-benchmarks
            { role: role, location: location, experience: experience }
            {
                median-salary: median-salary,
                percentile-25: percentile-25,
                percentile-75: percentile-75,
                percentile-90: percentile-90,
                sample-size: sample-size,
                last-updated: block-height,
                industry-premiums: (list)
            }
        )
        
        (ok true)
    )
)

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get job posting details
(define-read-only (get-job-posting (job-id uint))
    (map-get? job-postings { job-id: job-id })
)

;; Get skill demand metrics
(define-read-only (get-skill-demand (skill-name (string-ascii 50)) (period uint))
    (map-get? skill-demand-metrics { skill-name: skill-name, period: period })
)

;; Get career path
(define-read-only (get-career-path (path-id uint))
    (map-get? career-paths { path-id: path-id })
)

;; Get career profile
(define-read-only (get-career-profile (user principal))
    (map-get? career-profiles { user: user })
)

;; Get market report
(define-read-only (get-market-report (report-id uint))
    (map-get? market-reports { report-id: report-id })
)

;; Get salary benchmark
(define-read-only (get-salary-benchmark (role (string-ascii 100)) (location (string-ascii 50)) (experience (string-ascii 20)))
    (map-get? salary-benchmarks { role: role, location: location, experience: experience })
)

;; Get current market statistics
(define-read-only (get-market-stats)
    {
        total-job-postings: (var-get job-posting-counter),
        total-career-paths: (var-get career-path-counter),
        total-market-reports: (var-get market-analysis-counter),
        current-period: (/ block-height TREND_ANALYSIS_PERIOD)
    }
)

;; Check if job is still active
(define-read-only (is-job-active (job-id uint))
    (match (map-get? job-postings { job-id: job-id })
        job-posting (and (get active job-posting) (< block-height (get expiry-date job-posting)) (not (get filled job-posting)))
        false
    )
)

;; Get recommended career paths for user
(define-read-only (get-career-recommendations (user principal))
    (match (map-get? career-profiles { user: user })
        profile (ok (get target-roles profile))
        (err ERR_NOT_FOUND)
    )
)


;; title: job-market-analysis-and-career-guidance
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

