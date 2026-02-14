# Sprint Planning Document

## Sprint Framework

### Sprint Duration
**2 weeks per sprint**

### Sprint Cadence
- **Day 1 (Monday):** Sprint Planning (4 hours)
- **Daily:** Stand-up (15 minutes)
- **Day 10 (Friday):** Sprint Review (2 hours)
- **Day 10 (Friday):** Sprint Retrospective (1.5 hours)
- **Day 1-2:** Backlog refinement for next sprint (2 hours total)

### Working Days per Sprint
- 10 working days
- 8 hours/day effective development time
- 80 hours per developer per sprint

---

## Team Composition Recommendations

### Recommended Team Structure (6 Developers)

| Role | Count | Allocation | Focus Area |
|------|-------|------------|------------|
| **Tech Lead** | 1 | 100% | Architecture, backend leadership, code reviews |
| **Senior Backend Dev** | 1 | 100% | Core APIs, integrations, database |
| **Backend Dev** | 1 | 100% | Business logic, payment systems |
| **Senior Android Dev** | 1 | 100% | Android architecture, complex features |
| **Android Dev** | 1 | 100% | UI implementation, API integration |
| **Full-Stack/Web Dev** | 1 | 100% | Landing website, admin dashboard |

### Support Roles (Part-time)

| Role | Allocation | Responsibilities |
|------|------------|------------------|
| **DevOps Engineer** | 50% | CI/CD, infrastructure, monitoring setup |
| **UI/UX Designer** | 50% | Design system, mockups, prototypes |
| **QA Engineer** | 50% | Test planning, manual testing, automation |
| **Product Manager** | 75% | Requirements, prioritization, stakeholder mgmt |
| **Scrum Master** | 50% | Facilitation, impediment removal, process |

### Total Team: ~9 FTE

---

## Velocity Assumptions

### Story Point Scale
| Points | Estimated Hours | Description |
|--------|-----------------|-------------|
| 1 | 4-8 hours | Trivial change, well understood |
| 2 | 8-16 hours | Small feature, clear requirements |
| 3 | 16-24 hours | Medium complexity, some unknowns |
| 5 | 24-40 hours | Complex feature, significant work |
| 8 | 40-64 hours | Very complex, may need splitting |
| 13 | 64+ hours | Too large, must be split |

### Mapping MVP Estimates to Story Points

| MVP Size | Story Points Range |
|----------|-------------------|
| XS (1-2 days) | 1-2 points |
| S (3-5 days) | 3-5 points |
| M (1-2 weeks) | 5-8 points |
| L (2-3 weeks) | 8-13 points |
| XL (1+ month) | 13+ points (split) |

### Team Velocity Projection

**Sprint 1-2 (Onboarding/Ramp-up):**
- Expected velocity: 20-25 points/sprint
- Team learning curve, setup overhead

**Sprint 3-6 (Steady State):**
- Expected velocity: 35-45 points/sprint
- Team gelled, processes established

**Sprint 7+ (Optimization):**
- Expected velocity: 40-50 points/sprint
- Technical debt managed, automation in place

### Capacity Planning

**Per-Sprint Capacity (6 developers × 80 hours = 480 hours):**
- Effective development: ~360 hours (75%)
- Meetings/overhead: ~72 hours (15%)
- Buffer/uncertainty: ~48 hours (10%)

---

## Sprint Goals and Planning

### Sprint 1: Foundation & Architecture
**Duration:** Weeks 1-2
**Theme:** Setting the foundation

#### Sprint Goal
Establish the technical foundation with tenant architecture, authentication system, and development environment ready for feature development.

#### Planned Work

**Backend Team (Tech Lead + 2 Backend Devs):**
| Story | Points | Assignee |
|-------|--------|----------|
| 1.1 - Tenant Isolation Architecture | 13 | Tech Lead |
| 1.2 - Email/Password Authentication | 8 | Backend Dev 1 |
| 1.5 - API Infrastructure | 8 | Backend Dev 2 |
| Spike: MPesa API Research | 3 | Backend Dev 1 |

**Android Team (2 Android Devs):**
| Story | Points | Assignee |
|-------|--------|----------|
| 2.1 - Multi-Tenant App Architecture | 13 | Senior Android |
| Setup CI/CD pipeline | 3 | Android Dev |
| Project scaffolding and dependencies | 2 | Android Dev |

**Web Team (Full-Stack Dev):**
| Story | Points | Assignee |
|-------|--------|----------|
| 7.1 - Landing Website (v1 skeleton) | 8 | Full-Stack Dev |
| Design system setup | 3 | Full-Stack Dev |

**Total Points:** 58
**Target:** 25 points (expecting lower velocity in Sprint 1)

#### Sprint 1 Success Criteria
- [ ] Tenant architecture implemented and tested
- [ ] Basic authentication API functional
- [ ] Android project structure with multi-tenant support
- [ ] Landing website skeleton deployed
- [ ] Development environments standardized
- [ ] CI/CD pipeline basic setup complete

#### Key Risks
- Tenant isolation complexity may exceed estimates
- Third-party service account setup delays (MPesa, Google OAuth)

#### Definition of Done
- All code in main branch
- Unit tests passing
- Code reviewed and approved
- Deployed to dev environment
- Basic documentation complete

---

### Sprint 2: Authentication & Core UI
**Duration:** Weeks 3-4
**Theme:** Authentication flows and app foundation

#### Sprint Goal
Complete all authentication methods and establish core Android UI with navigation framework.

#### Planned Work

**Backend Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 1.3 - Google Sign-In | 5 | Backend Dev 2 |
| 1.4 - OTP Authentication | 8 | Backend Dev 1 |
| SMS provider integration (Twilio/Africastalking) | 5 | Backend Dev 1 |
| JWT token refresh mechanism | 3 | Tech Lead |

**Android Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 2.2 - Dynamic Branding System | 8 | Senior Android |
| 2.3 - Core Navigation & UI | 8 | Android Dev |
| Authentication screens (Email, Google, OTP) | 8 | Android Dev |

**Web Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 7.1 - Landing Website (complete) | 5 | Full-Stack Dev |
| 7.2 - Creator Application Portal | 5 | Full-Stack Dev |

**Total Points:** 55
**Target:** 30 points

#### Sprint 2 Success Criteria
- [ ] All three authentication methods working end-to-end
- [ ] Android app displays dynamic branding
- [ ] Navigation framework implemented
- [ ] Landing website content complete
- [ ] Creator application form functional

---

### Sprint 3: Content Management Foundation
**Duration:** Weeks 5-6
**Theme:** Content upload and storage

#### Sprint Goal
Enable content creators to upload files with support for large files up to 2GB and robust storage infrastructure.

#### Planned Work

**Backend Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 3.1 - Content Upload Infrastructure | 13 | Tech Lead |
| 3.2 - Content Storage & CDN | 8 | Backend Dev 1 |
| 3.3 - Content Metadata Management | 5 | Backend Dev 2 |
| File type validation and security | 5 | Backend Dev 2 |

**Android Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| Content upload UI | 8 | Senior Android |
| Upload progress and background handling | 5 | Android Dev |
| 2.4 - Offline Capabilities (basic) | 8 | Android Dev |

**Web Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 8.1 - Admin Dashboard (v1) | 8 | Full-Stack Dev |
| File management UI for admin | 5 | Full-Stack Dev |

**Total Points:** 65
**Target:** 35 points

#### Sprint 3 Success Criteria
- [ ] Files up to 2GB can be uploaded via API
- [ ] Chunked upload and resume working
- [ ] CDN integration for fast delivery
- [ ] Android upload UI with progress
- [ ] Basic admin dashboard functional

---

### Sprint 4: Payment Integration
**Duration:** Weeks 7-8
**Theme:** MPesa payment flows

#### Sprint Goal
Implement complete MPesa payment ecosystem including STK Push, Till Number, and Paybill integration.

#### Planned Work

**Backend Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 4.1 - MPesa STK Push Integration | 13 | Tech Lead |
| 4.2 - MPesa Till Number Integration | 8 | Backend Dev 1 |
| 4.3 - MPesa Paybill Integration | 8 | Backend Dev 2 |
| Payment webhook handling | 5 | Backend Dev 1 |
| Transaction reconciliation | 5 | Backend Dev 2 |

**Android Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 4.4 - Wallet & Transaction Management UI | 8 | Senior Android |
| Payment flow screens | 8 | Android Dev |
| 4.5 - Content Purchase Flow | 8 | Android Dev |

**Web Team:**
| Story | Points | Assignee |
|-------|--------|----------|
| 8.2 - User Management | 8 | Full-Stack Dev |
| Transaction monitoring for admin | 5 | Full-Stack Dev |

**Total Points:** 76
**Target:** 40 points

#### Sprint 4 Success Criteria
- [ ] All three MPesa payment methods working in sandbox
- [ ] Payment status tracking implemented
- [ ] Wallet UI displays balance and history
- [ ] Purchase flow complete from browse to download
- [ ] Admin can view and manage transactions

---

## Extended Sprint Planning (Sprints 5-8)

### Sprint 5: Creator Experience
**Duration:** Weeks 9-10
**Theme:** Creator tools and onboarding

#### Key Deliverables
- Complete creator onboarding workflow
- Creator dashboard with metrics
- Content management interface
- Basic analytics implementation

**Stories:** 5.1, 5.2, 5.3, 5.4
**Target Points:** 40-45

---

### Sprint 6: Consumer Experience
**Duration:** Weeks 11-12
**Theme:** Content discovery and consumption

#### Key Deliverables
- Content browsing and search
- Content preview functionality
- Library management for purchased content
- Enhanced offline support

**Stories:** 6.1, 6.2, 6.3, 6.4, 6.5
**Target Points:** 40-45

---

### Sprint 7: Polish & Admin
**Duration:** Weeks 13-14
**Theme:** Admin features and platform polish

#### Key Deliverables
- Complete admin dashboard
- Content moderation tools
- Revenue sharing implementation
- System monitoring setup
- Landing website SEO optimization

**Stories:** 4.6, 7.3, 8.3, 8.4
**Target Points:** 35-40

---

### Sprint 8: Testing & Hardening
**Duration:** Weeks 15-16
**Theme:** Quality assurance and launch preparation

#### Key Deliverables
- End-to-end testing complete
- Performance optimization
- Security audit
- Documentation finalized
- Production deployment
- Beta testing with select creators

**Activities:**
- Comprehensive testing
- Bug fixes
- Performance tuning
- Security hardening
- Load testing
- Documentation review
- Launch checklist completion

**Target Points:** 30-35 (mostly bug fixes and polish)

---

## Sprint Planning Guidelines

### Sprint Planning Checklist
- [ ] Product Owner presents sprint goal
- [ ] Team reviews top priority backlog items
- [ ] Technical approach discussed for each story
- [ ] Story points assigned (planning poker)
- [ ] Stories broken down into tasks
- [ ] Tasks estimated in hours
- [ ] Team capacity confirmed
- [ ] Sprint commitment made
- [ ] Sprint board updated

### Capacity Considerations

**Factors Reducing Capacity:**
- New team member onboarding (-20% first 2 sprints)
- Technical debt sprints (-15%)
- Production incidents (-variable)
- Holidays or PTO (-days off)
- Training or conferences (-days)

**Recommended Buffer:**
- Always plan for 80% of calculated capacity
- Reserve 20% for emergent work and bugs

### Story Selection Criteria

**Must be in sprint:**
- Story is well-defined and understood
- All dependencies are met
- Acceptance criteria are clear
- Design/mockups available (if needed)
- No outstanding blockers

**Should NOT be in sprint:**
- Dependencies not complete
- Requirements unclear
- Too large (needs splitting)
- External blockers (approvals, access)

### Sprint Review Format

1. **Demo (60 min):** Team demonstrates completed features
2. **Stakeholder feedback (30 min):** Gather input and questions
3. **Backlog review (30 min):** Discuss upcoming priorities

### Sprint Retrospective Format

1. **What went well?** (15 min)
2. **What could be improved?** (15 min)
3. **Action items** (15 min)
4. **Kudos/shout-outs** (15 min)

---

## Velocity Tracking

### Burndown Chart
- Updated daily with remaining work
- Track actual vs. ideal burndown
- Identify scope creep early

### Velocity Trend

| Sprint | Points Completed | Team Changes | Notes |
|--------|------------------|--------------|-------|
| Sprint 1 | 25 | - | Onboarding |
| Sprint 2 | 30 | - | Ramp-up continues |
| Sprint 3 | 35 | - | Steady state |
| Sprint 4 | 40 | - | Good velocity |
| Sprint 5 | 42 | - | Peak performance |
| Sprint 6 | 45 | - | Peak performance |
| Sprint 7 | 40 | - | Complex features |
| Sprint 8 | 35 | - | Bug fixes |
| **Average** | **37** | | |

---

## Sprint Dependencies

### Cross-Sprint Dependencies

```
Sprint 1 (Foundation)
    └── Sprint 2 (Auth)
            └── Sprint 3 (Content)
                    └── Sprint 4 (Payments)
                            └── Sprint 5 (Creator Tools)
                                    └── Sprint 6 (Consumer Features)
                                            └── Sprint 7 (Admin)
                                                    └── Sprint 8 (Hardening)
```

### Critical Path Through Sprints
1. **Tenant architecture** (Sprint 1) blocks everything
2. **Authentication** (Sprint 2) blocks creator onboarding
3. **Content upload** (Sprint 3) blocks content management
4. **Payments** (Sprint 4) blocks purchase flows
5. **All core features** must be complete before Sprint 8

---

## Risk Mitigation in Sprints

### High-Risk Stories

| Story | Risk | Mitigation Strategy |
|-------|------|---------------------|
| 1.1 - Tenant Architecture | High complexity | Tech Lead owns it; allocate extra time |
| 4.1 - MPesa STK Push | External dependency | Start sandbox setup Sprint 1; buffer time |
| 3.1 - Content Upload | Technical complexity | Spike completed first; chunk into smaller stories |
| 2.1 - Multi-Tenant App | New pattern for team | Pair programming; architecture review |

### Contingency Planning

**If Sprint is Behind:**
1. Identify lowest priority story to move out
2. Consider pair programming on critical path
3. Reduce scope of non-critical stories
4. Extend daily standup to identify blockers
5. Work with Product Owner to re-prioritize

**Definition of "Behind":**
- Day 5 of sprint: <40% stories complete
- Day 8 of sprint: <70% stories complete

---

## Post-MVP Sprint Planning

### Sprint 9-12: Enhancements
- Advanced analytics
- Recommendation engine v1
- Social features (ratings, reviews)
- Push notifications
- Improved search (Elasticsearch)

### Sprint 13-16: Scale & Optimize
- Performance optimization
- Caching improvements
- Database optimization
- CDN optimization
- Load testing and tuning

---

## Team Norms

### Working Agreements
1. **Core hours:** 10:00 AM - 4:00 PM (overlap time)
2. **Standup time:** 9:30 AM daily
3. **Code review SLA:** 4 hours during core hours
4. **Testing:** Every story must have unit tests
5. **Documentation:** API changes documented immediately
6. **Communication:** Slack for async, video for complex discussions

### Definition of Ready
- Story has clear acceptance criteria
- Story is estimated
- No unresolved dependencies
- Design/mockups complete (if UI)
- Technical approach understood

### Definition of Done
- Code implemented and reviewed
- Unit tests passing (>70% coverage)
- Integration tests passing
- QA validation complete
- Documentation updated
- Deployed to staging
- Product owner acceptance

---

## Sprint Calendar Template

### Week Structure

| Day | Morning | Afternoon |
|-----|---------|-----------|
| **Monday** | Sprint Planning (4h) | Development |
| **Tuesday** | Standup + Development | Development |
| **Wednesday** | Standup + Development | Development |
| **Thursday** | Standup + Development | Development |
| **Friday** | Standup + Development | Sprint Review/Retro |

### Sprint Schedule (16 Weeks)

| Sprint | Dates | Focus |
|--------|-------|-------|
| Sprint 0 | Jan 27 - Jan 31 | Setup, Spikes, Architecture |
| Sprint 1 | Feb 3 - Feb 14 | Foundation |
| Sprint 2 | Feb 17 - Feb 28 | Authentication |
| Sprint 3 | Mar 3 - Mar 14 | Content Management |
| Sprint 4 | Mar 17 - Mar 28 | Payments |
| Sprint 5 | Mar 31 - Apr 11 | Creator Experience |
| Sprint 6 | Apr 14 - Apr 25 | Consumer Experience |
| Sprint 7 | Apr 28 - May 9 | Admin & Polish |
| Sprint 8 | May 12 - May 23 | Testing & Launch Prep |
| **MVP Launch** | **May 26** | **Go Live** |

---

*Document Version: 1.0*  
*Last Updated: 2026-02-14*
