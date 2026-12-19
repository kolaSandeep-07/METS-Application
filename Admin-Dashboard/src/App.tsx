import { useEffect, useMemo, useState, type FormEvent } from 'react'
import { api, clearAdminSession, getAdminSession, saveAdminSession, type AdminUser, type DashboardSummary } from './api'
import { Activity, ArrowDownRight, ArrowRight, Bell, BriefcaseBusiness, CalendarDays, Check, CheckCheck, ChevronDown, ChevronLeft, ChevronRight, CircleHelp, ClipboardCheck, Clock3, Download, Ellipsis, FileBarChart, Gauge, LayoutDashboard, MapPin, Menu, Plus, Search, Settings, ShieldCheck, SlidersHorizontal, Users, Wallet, X } from 'lucide-react'
import { Area, AreaChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts'

type Page = 'Dashboard' | 'Employees' | 'Teams & Territories' | 'Attendance & Leave' | 'Live Tracking' | 'Field Visits' | 'Targets' | 'Performance' | 'Salary & Incentives' | 'Payroll' | 'Reports' | 'Notifications' | 'Audit Logs' | 'Settings' | 'My Profile'
type Employee = { name: string; id: string; role: string; team: string; location: string; status: string; lead: string; joined: string; face: string; email?: string; phone?: string; apiId?: number; userId?: number; employeeCode?: string }
type TeamRecord = { name: string; lead: string; members: string; territories: string; schedule: string; status: string; apiId?: number; teamLeadUserId?: number }
type EmployeeFormValues = { name: string; email: string; phone: string; role: string; team: string; lead: string; employeeCode: string; password: string }
type TeamFormValues = { name: string; lead: string; territories: string; schedule: string }
const employees: Employee[] = [
  { name: 'Anita Sharma', id: 'EMP-1042', role: 'Market Executive', team: 'Chennai North · Zone 3', location: 'Chennai, India', status: 'Active', lead: 'R. Kumar', joined: '12 Mar 2024', face: 'AS' },
  { name: 'Vikram Rao', id: 'EMP-1057', role: 'Market Executive', team: 'Chennai North · Zone 1', location: 'Chennai, India', status: 'Active', lead: 'R. Kumar', joined: '02 Aug 2024', face: 'VR' },
  { name: 'Rohit Kumar', id: 'EMP-0211', role: 'Team Lead', team: 'Chennai North', location: 'Chennai, India', status: 'Active', lead: '—', joined: '05 Jan 2022', face: 'RK' },
  { name: 'Meera Nair', id: 'EMP-1090', role: 'Market Executive', team: 'Bengaluru East · Zone 2', location: 'Bengaluru, India', status: 'On leave', lead: 'S. Iyer', joined: '19 Oct 2025', face: 'MN' },
  { name: 'Sunil Das', id: 'EMP-0988', role: 'Market Executive', team: 'Hyderabad · Zone 4', location: 'Hyderabad, India', status: 'Inactive', lead: 'A. Reddy', joined: '01 Feb 2023', face: 'SD' },
  { name: 'Neha Shah', id: 'EMP-1120', role: 'Market Executive', team: 'Bengaluru East · Zone 1', location: 'Bengaluru, India', status: 'Active', lead: 'S. Iyer', joined: '08 May 2025', face: 'NS' },
]
const sections: { label: string; items: { name: Page; icon: typeof LayoutDashboard }[] }[] = [
  { label: 'OVERVIEW', items: [{ name: 'Dashboard', icon: LayoutDashboard }] },
  { label: 'PEOPLE', items: [{ name: 'Employees', icon: Users }, { name: 'Teams & Territories', icon: BriefcaseBusiness }] },
  { label: 'OPERATIONS', items: [{ name: 'Attendance & Leave', icon: Clock3 }, { name: 'Live Tracking', icon: MapPin }, { name: 'Field Visits', icon: ClipboardCheck }] },
  { label: 'PERFORMANCE', items: [{ name: 'Targets', icon: Gauge }, { name: 'Performance', icon: Activity }] },
  { label: 'PAYROLL', items: [{ name: 'Salary & Incentives', icon: Wallet }, { name: 'Payroll', icon: Wallet }] },
  { label: 'SYSTEM', items: [{ name: 'Reports', icon: FileBarChart }, { name: 'Notifications', icon: Bell }, { name: 'Audit Logs', icon: ShieldCheck }, { name: 'Settings', icon: Settings }] },
]
const visits = [{ day: 'Nov 20', visits: 31, approved: 26 }, { day: 'Nov 22', visits: 43, approved: 38 }, { day: 'Nov 24', visits: 36, approved: 32 }, { day: 'Nov 26', visits: 55, approved: 49 }, { day: 'Nov 28', visits: 48, approved: 43 }, { day: 'Nov 30', visits: 61, approved: 55 }, { day: 'Dec 03', visits: 53, approved: 47 }]
const teams = [{ name: 'Chennai North', lead: 'R. Kumar', present: '34/38', visits: 412, achievement: 92 }, { name: 'Bengaluru East', lead: 'S. Iyer', present: '29/33', visits: 301, achievement: 74 }, { name: 'Hyderabad', lead: 'A. Reddy', present: '27/35', visits: 188, achievement: 48 }]
const initialTeamDirectory: TeamRecord[] = [{ name: 'Chennai North', lead: 'R. Kumar', members: '38', territories: 'Zones 1–4', schedule: 'Mon–Sat 9:30–18:30', status: 'Active' }, { name: 'Chennai South', lead: 'P. Menon', members: '31', territories: 'Zones 5–8', schedule: 'Mon–Sat 9:30–18:30', status: 'Active' }, { name: 'Bengaluru East', lead: 'S. Iyer', members: '33', territories: 'Zones 1–3', schedule: 'Mon–Fri 10:00–19:00', status: 'Active' }, { name: 'Hyderabad', lead: 'A. Reddy', members: '35', territories: 'Zones 1–5', schedule: 'Mon–Sat 9:30–18:30', status: 'Active' }, { name: 'Pune (pilot)', lead: '—', members: '0', territories: '—', schedule: '—', status: 'No lead' }]

function App() {
  const [loggedIn, setLoggedIn] = useState(false)
  const [adminUser, setAdminUser] = useState<AdminUser | null>(null)
  const [dashboardSummary, setDashboardSummary] = useState<DashboardSummary | null>(null)
  const [moduleData, setModuleData] = useState<Record<string, any[]>>({})
  const [moduleLoading, setModuleLoading] = useState(false)
  const [apiLoading, setApiLoading] = useState(false)
  const [apiError, setApiError] = useState('')
  const [page, setPage] = useState<Page>('Dashboard')
  const [employeeData, setEmployeeData] = useState<Employee[]>([])
  const [teamDirectory, setTeamDirectory] = useState<TeamRecord[]>([])
  const [dialog, setDialog] = useState<'employee' | 'team' | null>(null)
  const [profileMenuOpen, setProfileMenuOpen] = useState(false)
  const [query, setQuery] = useState('')
  const [mobileNav, setMobileNav] = useState(false)
  const [period, setPeriod] = useState('Today')
  const [notice, setNotice] = useState('')
  const [selected, setSelected] = useState<Employee | null>(null)
  const [tab, setTab] = useState('All visits')
  const [filter, setFilter] = useState('All status')
  const [unread, setUnread] = useState(7)
  const [toggles, setToggles] = useState<Record<string, boolean>>({})
  const notify = (message: string) => { setNotice(message); window.setTimeout(() => setNotice(''), 2600) }
  const loadAdminData = async () => {
    setApiLoading(true); setApiError('')
    try {
      const [summary, rawEmployees, rawTeams, rawLeads] = await Promise.all([
        api.get<DashboardSummary>('/admin/dashboard-summary'),
        api.get<any[]>('/admin/employees?skip=0&limit=200'),
        api.get<any[]>('/admin/teams'),
        api.get<any[]>('/admin/team-leads?skip=0&limit=200'),
      ])
      setDashboardSummary(summary)
      setEmployeeData([...rawEmployees.map((e: any) => ({ name:e.full_name, id:e.employee_code, employeeCode:e.employee_code, role:'Market Executive', team:e.territory || 'Unassigned', location:e.territory || '—', status:e.is_active?'Active':'Inactive', lead:'—', joined:'—', face:(e.full_name || '?').split(/\\s+/).map((p:string)=>p[0]).join('').slice(0,2).toUpperCase(), email:e.email, phone:e.mobile, apiId:e.id, userId:e.user_id })), ...rawLeads.map((e:any)=>({name:e.full_name,id:e.team_lead_code || String(e.user_id),role:'Team Lead',team:e.team_name || 'Unassigned',location:'—',status:e.is_active?'Active':'Inactive',lead:'—',joined:'—',face:(e.full_name || '?').split(/\\s+/).map((p:string)=>p[0]).join('').slice(0,2).toUpperCase(),email:e.email,phone:e.mobile,userId:e.user_id}))])
      setTeamDirectory(rawTeams.map((t: any) => ({ name:t.team_name, lead:rawLeads.find((lead:any)=>lead.user_id===t.team_lead_user_id)?.full_name || (t.team_lead_user_id ? 'Lead #'+t.team_lead_user_id : 'Unassigned'), members:'—', territories:t.territory || '—', schedule:'—', status:t.is_active?'Active':'Inactive', apiId:t.id, teamLeadUserId:t.team_lead_user_id })))
    } catch (error) { const message = error instanceof Error ? error.message : 'Unable to load admin data'; setApiError(message); notify(message) }
    finally { setApiLoading(false) }
  }
  useEffect(() => {
    const token = getAdminSession()
    if (!token) return
    api.get<AdminUser>('/auth/me').then(user => {
      if (user.role !== 'admin') throw new Error('This dashboard is for admin accounts only.')
      setAdminUser(user); setLoggedIn(true); void loadAdminData()
    }).catch(() => { clearAdminSession(); setLoggedIn(false) })
  }, [])
  const signIn = async (email:string, password:string) => {
    const result = await api.post<{access_token:string;user:AdminUser}>('/auth/login',{email,password})
    if (result.user.role !== 'admin') throw new Error('This dashboard is for admin accounts only.')
    saveAdminSession(result.access_token); setAdminUser(result.user); setLoggedIn(true); await loadAdminData()
  }
  const go = (next: Page) => { setPage(next); setMobileNav(false) }
  useEffect(() => {
    if (!loggedIn || page === 'Dashboard' || page === 'Employees' || page === 'Teams & Territories' || page === 'Settings' || page === 'My Profile') return
    let active = true
    setModuleLoading(true); setApiError('')
    const asRows=(value:any):any[]=>Array.isArray(value)?value:Array.isArray(value?.items)?value.items:Array.isArray(value?.performance)?value.performance:Array.isArray(value?.employees)?value.employees:Array.isArray(value?.teams)?value.teams:[]
    const jobs:Record<string,Promise<any[]>>={
      'Attendance & Leave':Promise.all([api.get<any[]>('/admin/attendance?limit=100'),api.get<any[]>('/leaves/admin/all?limit=100'),api.get<any[]>('/attendance/corrections/admin/all?skip=0&limit=100')]).then(([a,l,c])=>[...a.map(x=>({...x,_kind:'attendance'})),...l.map(x=>({...x,_kind:'leave'})),...c.map(x=>({...x,_kind:'correction'}))]),
      'Live Tracking':api.get<any[]>('/tracking/live'),
      'Field Visits':api.get<any>('/visits?skip=0&limit=100').then(asRows),
      'Targets':api.get<any>('/targets?skip=0&limit=100').then(asRows),
      'Performance':api.get<any>('/performance/admin-summary').then(x=>[{...x,_kind:'summary'},...asRows(x.team_performance).map(y=>({...y,_kind:'team'}))]),
      'Salary & Incentives':Promise.all([api.get<any[]>('/payroll/salary-structures?skip=0&limit=100'),api.get<any[]>('/payroll/salary-assignments?skip=0&limit=100')]).then(([a,b])=>[...a.map(x=>({...x,_kind:'structure'})),...b.map(x=>({...x,_kind:'assignment'}))]),
      'Reports':Promise.all([api.get<any>('/reports/employee-performance?period=monthly'),api.get<any>('/reports/team-performance?period=monthly')]).then(([a,b])=>[...asRows(a).map(x=>({...x,_kind:'employee-report'})),...asRows(b).map(x=>({...x,_kind:'team-report'}))]),
      'Notifications':api.get<any>('/notifications/me?skip=0&limit=100').then(asRows),
      'Audit Logs':api.get<any>('/audit-logs?skip=0&limit=100').then(asRows),
      'Payroll':api.get<any[]>('/payroll/periods?skip=0&limit=100'),
    }
    const load=jobs[page]
    if(!load){setModuleLoading(false);return}
    load.then(rows=>{if(!active)return;setModuleData(current=>({...current,[page]:rows}));setApiError('')})
      .catch(error=>{if(active){const message=error instanceof Error?error.message:'Unable to load module data';setApiError(message);notify(message)}})
      .finally(()=>{if(active)setModuleLoading(false)})
    return()=>{active=false}
  },[loggedIn,page])
  const filtered = useMemo(() => employeeData.filter(e => `${e.name} ${e.id} ${e.team} ${e.role}`.toLowerCase().includes(query.toLowerCase()) && (filter === 'All status' || e.status === filter)), [employeeData, query, filter])
  const act = (label: string) => notify(`${label} is not connected to a supported backend workflow yet.`)
  const logOut = () => { setProfileMenuOpen(false); clearAdminSession(); setAdminUser(null); setLoggedIn(false) }
  const createEmployee = async (values: EmployeeFormValues) => {
    try {
      const team = teamDirectory.find(t => t.name === values.team)
      if (!team?.apiId) throw new Error('Select a team loaded from the server.')
      await api.post('/admin/employees',{full_name:values.name,email:values.email,password:values.password,employee_code:values.employeeCode,mobile:values.phone || null,territory:team.territories,team_id:team.apiId})
      setDialog(null); notify(`${values.name} was created on the server.`); await loadAdminData()
    } catch (error) { notify(error instanceof Error ? error.message : 'Employee creation failed.') }
  }
  const createTeam = async (values: TeamFormValues) => {
    try {
      const lead = employeeData.find(e => e.name === values.lead && e.userId)
      if (!lead?.userId) throw new Error('A valid Team Lead account is required before creating a team.')
      await api.post('/admin/teams',{team_name:values.name,team_lead_user_id:lead.userId,territory:values.territories})
      setDialog(null); notify(`${values.name} was created on the server.`); await loadAdminData()
    } catch (error) { notify(error instanceof Error ? error.message : 'Team creation failed.') }
  }
  if (!loggedIn) return <SignIn onSignIn={signIn} />
  return <div className="app-shell">
    <aside className={`sidebar ${mobileNav ? 'sidebar-open' : ''}`}>
      <div className="brand"><div className="mets-logo">METS</div><div><b>Admin Console</b><span>Market Exec Tracking</span></div><button className="mobile-close icon-button" onClick={() => setMobileNav(false)} aria-label="Close menu"><X size={18}/></button></div>
      <nav className="nav">{sections.map(group => <div className="nav-group" key={group.label}><div className="nav-label">{group.label}</div>{group.items.map(item => { const Icon = item.icon; return <button key={item.name} className={`nav-item ${page === item.name ? 'active' : ''}`} onClick={() => go(item.name)}><Icon size={17}/><span>{item.name}</span>{item.name === 'Field Visits' && <em>233</em>}</button> })}</div>)}</nav>
      <div className="sidebar-bottom"><button className="help-card" onClick={() => act('Help center')}><CircleHelp size={18}/><span><b>Need a hand?</b><small>Visit the help center</small></span><ArrowRight size={15}/></button><div className="profile-controls"><button className="profile" onClick={() => go('My Profile')}><div className="profile-avatar">{(adminUser?.full_name || 'AD').slice(0,2).toUpperCase()}</div><span><b>{adminUser?.full_name || 'Administrator'}</b><small>Administrator</small></span></button><button className="profile-more" aria-label="Profile menu" aria-expanded={profileMenuOpen} onClick={() => setProfileMenuOpen(open => !open)}><Ellipsis size={19}/></button>{profileMenuOpen && <div className="profile-menu"><button onClick={logOut}>Log out</button></div>}</div></div>
    </aside>{mobileNav && <button className="scrim" aria-label="Close navigation" onClick={() => setMobileNav(false)}/>}
    <main className="main-area"><header className="topbar"><div className="crumb"><button className="mobile-menu icon-button" onClick={() => setMobileNav(true)} aria-label="Open menu"><Menu size={20}/></button><div className="global-search"><Search size={17}/><input aria-label="Search employees, visits, teams" placeholder="Search employees, visits, teams..." value={query} onChange={e => setQuery(e.target.value)}/><kbd>/</kbd></div></div><div className="top-actions"><button className="org-button" onClick={() => act('Organization switcher')}>Org: Default company <ChevronDown size={14}/></button><button className="bell-button" onClick={() => { setUnread(unread ? 0 : 7); go('Notifications') }}>Bell <span>{unread}</span></button><button className="admin-avatar admin-avatar-button" aria-label="Open my profile" onClick={() => go('My Profile')}>{(adminUser?.full_name || 'AD').slice(0,2).toUpperCase()}</button><button className="admin-name admin-profile-link" onClick={() => go('My Profile')}><b>{adminUser?.full_name || 'Administrator'}</b><small>Administrator</small></button><button className="btn btn-small" onClick={logOut}>Log out</button></div></header>
      <div className="page-content">{apiError && <div className="detail-note">API: {apiError}</div>}{apiLoading && <div className="detail-note">Loading live dashboard data…</div>}{page === 'Dashboard' ? <Dashboard period={period} setPeriod={setPeriod} go={go} act={act} summary={dashboardSummary}/> : <Module page={page} rows={filtered} moduleData={moduleData[page] || []} moduleLoading={moduleLoading} teams={teamDirectory} teamLeads={employeeData.filter(employee => employee.role === 'Team Lead')} query={query} setQuery={setQuery} filter={filter} setFilter={setFilter} selected={selected} setSelected={setSelected} tab={tab} setTab={setTab} toggles={toggles} setToggles={setToggles} act={act} go={go} onNotify={notify} onAddEmployee={() => setDialog('employee')} onCreateTeam={() => setDialog('team')}/>}<footer className="footer"><span>© 2026 METS · Market Exec Tracking</span><span>API status shown in module results <i className="live-dot"/> <button onClick={() => act('Help center')}>Help center</button></span></footer></div>
    </main>{dialog === 'employee' && <EmployeeDialog teams={teamDirectory} teamLeads={employeeData.filter(employee => employee.role === 'Team Lead')} onClose={() => setDialog(null)} onSubmit={createEmployee} />}{dialog === 'team' && <TeamDialog teamLeads={employeeData.filter(employee => employee.role === 'Team Lead')} onClose={() => setDialog(null)} onSubmit={createTeam} />}{notice && <div className="toast"><Check size={16}/>{notice}<button onClick={() => setNotice('')} aria-label="Dismiss"><X size={14}/></button></div>}
  </div>
}

function DialogFrame({ title, description, onClose, children }: { title: string; description: string; onClose: () => void; children: React.ReactNode }) {
  return <div className="dialog-backdrop" onMouseDown={event => { if (event.target === event.currentTarget) onClose() }}><section className="dialog-card" role="dialog" aria-modal="true" aria-labelledby="dialog-title"><header className="dialog-header"><div><h2 id="dialog-title">{title}</h2><p>{description}</p></div><button className="icon-button" type="button" onClick={onClose} aria-label="Close dialog"><X size={18}/></button></header>{children}</section></div>
}

function EmployeeDialog({ teams, teamLeads, onClose, onSubmit }: { teams: TeamRecord[]; teamLeads: Employee[]; onClose: () => void; onSubmit: (values: EmployeeFormValues) => void }) {
  const submit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    onSubmit({ name: String(form.get('name')).trim(), email: String(form.get('email')).trim(), phone: String(form.get('phone')).trim(), role: String(form.get('role')), team: String(form.get('team')), lead: String(form.get('lead') || '—'), employeeCode:String(form.get('employeeCode')).trim(), password:String(form.get('password')) })
  }
  return <DialogFrame title="Add employee" description="Add the employee profile and assign their role and team." onClose={onClose}>
    <form className="dialog-form" onSubmit={submit}>
      <div className="dialog-fields"><label>Full name<input className="control" name="name" placeholder="e.g. Kavya Patel" autoFocus required /></label><label>Work email<input className="control" name="email" type="email" placeholder="name@company.com" required /></label><label>Employee code<input className="control" name="employeeCode" required placeholder="e.g. METS-1001" /></label><label>Initial password<input className="control" name="password" type="password" minLength={8} required /></label><label>Phone number<input className="control" name="phone" type="tel" placeholder="+91 98765 43210" /></label><label>Role<input className="control" value="Market Executive" readOnly /></label><label>Team<select className="control" name="team" defaultValue={teams[0]?.name || ''} required>{teams.map(team => <option key={team.name}>{team.name}</option>)}</select></label><label>Reports to<select className="control" name="lead" defaultValue=""><option value="">Unassigned</option>{teamLeads.map(lead => <option key={lead.id} value={lead.name}>{lead.name}</option>)}</select></label></div>
      <div className="dialog-actions"><button className="btn" type="button" onClick={onClose}>Cancel</button><button className="btn btn-primary" type="submit"><Plus size={15}/>Create employee</button></div>
    </form>
  </DialogFrame>
}

function TeamDialog({ teamLeads, onClose, onSubmit }: { teamLeads: Employee[]; onClose: () => void; onSubmit: (values: TeamFormValues) => void }) {
  const submit = (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault()
    const form = new FormData(event.currentTarget)
    onSubmit({ name: String(form.get('name')).trim(), lead: String(form.get('lead') || '—'), territories: String(form.get('territories')).trim(), schedule: String(form.get('schedule')).trim() })
  }
  return <DialogFrame title="Create team" description="Set up a team, assign a Team Lead, and define its territory and schedule." onClose={onClose}>
    <form className="dialog-form" onSubmit={submit}>
      <div className="dialog-fields"><label>Team name<input className="control" name="name" placeholder="e.g. Chennai Central" autoFocus required /></label><label>Team Lead<select className="control" name="lead" defaultValue=""><option value="">Unassigned</option>{teamLeads.map(lead => <option key={lead.id} value={lead.name}>{lead.name}</option>)}</select></label><label>Territory / zones<input className="control" name="territories" placeholder="e.g. Zones 1–4" required /></label><label>Work schedule<input className="control" name="schedule" defaultValue="Mon–Sat 9:30–18:30" required /></label></div>
      <div className="dialog-actions"><button className="btn" type="button" onClick={onClose}>Cancel</button><button className="btn btn-primary" type="submit"><Plus size={15}/>Create team</button></div>
    </form>
  </DialogFrame>
}

function SignIn({ onSignIn }: { onSignIn: (email:string,password:string) => Promise<void> }) {
  const [error,setError]=useState('')
  const submit = async (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault(); setError('')
    const form = new FormData(event.currentTarget)
    try { await onSignIn(String(form.get('email')),String(form.get('password'))) } catch (e) { setError(e instanceof Error ? e.message : 'Sign in failed') }
  }

  return <main className="signin-page">
    <section className="signin-brand-panel">
      <div className="signin-brand-copy">
        <span className="signin-eyebrow">METS · ADMIN CONSOLE</span>
        <h1>Field activity, verified.<br />Targets and payroll, traceable.</h1>
        <p>Employees, teams, attendance with face verification, visit approvals, targets and payroll in one place.</p>
        <div className="signin-illustration" aria-hidden="true"><span>METS</span></div>
      </div>
    </section>
    <section className="signin-form-panel">
      <form className="signin-card" onSubmit={submit}>
        <h2>Sign in</h2>
        <p className="signin-description">Administrator accounts only. Team Leads and Executives use the mobile apps.</p>
        <label htmlFor="signin-email">Work email</label>
        <input id="signin-email" name="email" type="email" placeholder="admin@company.com" autoComplete="username" required />
        <label htmlFor="signin-password">Password</label>
        <input id="signin-password" name="password" type="password" placeholder="Enter your password" autoComplete="current-password" required />
        <div className="signin-options"><label className="remember-option"><input type="checkbox" /> Keep me signed in on this device</label><span className="text-button" title="Password reset is not yet provided by the backend">Password reset unavailable</span></div>
        <button className="signin-submit" type="submit">Sign in</button>
        {error && <p className="signin-demo-note" role="alert">{error}</p>}<p className="signin-demo-note">Sign in with an active METS administrator account. Authentication is verified by the METS API.</p>
      </form>
    </section>
  </main>
}

function PageHeading({title, subtitle, action, onAction, children}:{title:string;subtitle:string;action?:string;onAction?:()=>void;children?:React.ReactNode}) { return <div className="page-heading"><div><h1>{title}</h1><p>{subtitle}</p></div><div className="heading-tools">{children}{action && <button className="btn btn-primary" onClick={onAction}><Plus size={16}/>{action}</button>}</div></div> }
function Card({children,className='',onClick}:{children:React.ReactNode;className?:string;onClick?:()=>void}) { return <section className={`card ${className} ${onClick?'card-actionable':''}`} onClick={onClick} role={onClick?'button':undefined} tabIndex={onClick?0:undefined} onKeyDown={onClick?event=>{if(event.key==='Enter'||event.key===' '){event.preventDefault();onClick()}}:undefined}>{children}</section> }
function Dashboard({period,setPeriod,go,act,summary}:{period:string;setPeriod:(v:string)=>void;go:(p:Page)=>void;act:(s:string)=>void;summary:DashboardSummary|null}) {
  const destinations:Page[]=['Employees','Attendance & Leave','Live Tracking','Field Visits','Field Visits','Targets','Payroll']
  const stats = [{label:'Total employees',value:String(summary?.total_employees ?? '—'),detail:`${summary?.total_teams ?? '—'} active teams`}, {label:'Present today',value:String(summary?.employees_checked_in_today ?? '—'),detail:'Employees checked in today'}, {label:'Active field staff',value:'—',detail:'Live GPS count not summarized by this endpoint'}, {label:'Visits today',value:'—',detail:'Visit totals not returned by summary endpoint'}, {label:'Pending attendance approvals',value:String(summary?.pending_attendance_approvals ?? '—'),detail:'Attendance awaiting review'}, {label:'Target achievement',value:'—',detail:'No approved aggregate supplied'}, {label:'Payroll',value:'—',detail:'Payroll lifecycle is not available'}]
  const attention = [{tag:'Face',tone:'red',text:'14 failed face verifications',button:'Review',page:'Attendance & Leave' as Page},{tag:'Flag',tone:'amber',text:'9 visits flagged low-confidence GPS',button:'Review',page:'Field Visits' as Page},{tag:'Stale',tone:'amber',text:'233 approvals pending > 24h',button:'Open',page:'Field Visits' as Page},{tag:'Payroll',tone:'blue',text:'Nov batch awaiting your approval',button:'Open',page:'Payroll' as Page},{tag:'Leave',tone:'gray',text:'6 leave / correction requests',button:'Open',page:'Attendance & Leave' as Page}]
  return <>
    <PageHeading title="Dashboard" subtitle="Organisation overview · Thursday, 3 Dec 2026"><select className="control" value={period} onChange={e=>setPeriod(e.target.value)}><option>Today</option><option>Last 7 days</option><option>Last 30 days</option></select><select className="control"><option>All teams</option><option>Chennai North</option><option>Bengaluru East</option><option>Hyderabad</option></select><button className="btn" onClick={()=>act('Dashboard export')}><Download size={15}/>Export</button></PageHeading>
    <div className="stats-grid">{stats.map((s,index)=><Card className="stat-card" key={s.label} onClick={()=>go(destinations[index])}><span>{s.label}</span><b>{s.value}</b><small>{s.detail}</small><small className="card-link-hint">Open {destinations[index]} →</small></Card>)}</div>
    <div className="dashboard-grid"><Card className="chart-card"><div className="card-heading"><h2>Illustrative sample activity — not live data</h2><div className="tabs"><button className={period!=='Attendance'?'tab-active':''} onClick={()=>setPeriod('Last 7 days')}>Visits</button><button className={period==='Attendance'?'tab-active':''} onClick={()=>setPeriod('Attendance')}>Attendance</button></div></div><div className="chart-legend"><span><i className="legend-blue"/>Visits submitted</span><span><i className="legend-green"/>Approved</span><b>642 <small>today</small></b></div><div className="chart-wrap"><ResponsiveContainer width="100%" height="100%"><AreaChart data={visits} margin={{top:12,right:10,left:-20,bottom:0}}><defs><linearGradient id="visitFill" x1="0" y1="0" x2="0" y2="1"><stop offset="0%" stopColor="#315be3" stopOpacity={.18}/><stop offset="95%" stopColor="#315be3" stopOpacity={0}/></linearGradient></defs><CartesianGrid vertical={false} stroke="#e6e9ef" strokeDasharray="4 5"/><XAxis dataKey="day" axisLine={false} tickLine={false} tick={{fill:'#697484',fontSize:11}} dy={9}/><YAxis axisLine={false} tickLine={false} tick={{fill:'#697484',fontSize:11}}/><Tooltip contentStyle={{border:'1px solid #d8dce5',borderRadius:6,fontSize:12}}/><Area type="monotone" dataKey="visits" stroke="#315be3" strokeWidth={2.5} fill="url(#visitFill)"/><Area type="monotone" dataKey="approved" stroke="#188a57" strokeWidth={2} fill="none"/></AreaChart></ResponsiveContainer></div><div className="chart-footer"><span>Prototype chart data; use the Reports module for live report results</span><button className="text-link" onClick={()=>go('Reports')}>View report <ArrowRight size={14}/></button></div></Card>
      <Card className="attention-card"><div className="card-heading"><h2>Sample attention items — not live</h2><span className="count-pill red">5</span></div>{attention.map(a=><div className="attention-row" key={a.tag}><span className={`pill ${a.tone}`}>{a.tag}</span><b>{a.text}</b><button className="btn btn-small" onClick={()=>go(a.page)}>{a.button}</button></div>)}</Card>
      <Card className="team-card"><div className="card-heading"><h2>Team performance — target achievement</h2><button className="text-link" onClick={()=>go('Performance')}>Full analytics →</button></div><div className="table-scroll"><table><thead><tr><th>Team</th><th>Lead</th><th>Present</th><th>Visits (appr.)</th><th>Achievement</th></tr></thead><tbody>{teams.map(t=><tr key={t.name}><td><b>{t.name}</b></td><td>{t.lead}</td><td>{t.present}</td><td>{t.visits}</td><td><div className="progress"><i style={{width:`${t.achievement}%`,background:t.achievement>80?'#188a57':t.achievement>55?'#315be3':'#c43e3e'}}/></div><small>{t.achievement}%</small></td></tr>)}</tbody></table></div></Card>
      <Card className="map-card"><div className="card-heading"><h2>Live field snapshot</h2><button className="text-link" onClick={()=>go('Live Tracking')}>Open map →</button></div><div className="map-placeholder"><div className="map-roads"/><span className="map-marker marker-one"><MapPin size={24} fill="currentColor"/></span><span className="map-marker marker-two"><MapPin size={24} fill="currentColor"/></span><span className="map-marker marker-three"><MapPin size={24} fill="currentColor"/></span><b>MINI MAP · active executives</b></div><small className="map-caption">Last location update received: 16:31 · 174 sharing</small></Card>
    </div>
  </>
}

const meta:Record<Page,{subtitle:string;action?:string}>={
  Dashboard:{subtitle:'Organisation overview'},Employees:{subtitle:'Create, update, deactivate and assign reporting lines',action:'Add employee'},'Teams & Territories':{subtitle:'Teams, Team Leads, members, territories and work schedules',action:'Create team'},'Attendance & Leave':{subtitle:'Face-verified check-in / check-out, corrections, leave and exceptions'},'Live Tracking':{subtitle:'Live / last-known location during check-in to check-out only'},'Field Visits':{subtitle:'Monitor Team Lead decisions; override only with reason',action:'Export'},Targets:{subtitle:'Define metrics, assign to employees or teams, track achievement',action:'Create target'},Performance:{subtitle:'Employee-wise, Team Lead-wise and team-wise views',action:'Export'},'Salary & Incentives':{subtitle:'Configurable, effective-dated and versioned',action:'New structure'},Payroll:{subtitle:'Calculate → verify → approve → pay, with hold and reversal',action:'Create payroll period'},Reports:{subtitle:'Run, preview and export — PDF, Excel, CSV'},Notifications:{subtitle:'In-app inbox and push settings',action:'Mark all read'},'Audit Logs':{subtitle:'Immutable, read-only record of sensitive actions',action:'Export'},Settings:{subtitle:'Policies that drive attendance, tracking, approvals and payroll',action:'Save changes'},'My Profile':{subtitle:'Your account details and administrator access'}
}
function Module({page,rows,moduleData,moduleLoading,teams,teamLeads,onNotify,query,setQuery,filter,setFilter,selected,setSelected,tab,setTab,toggles,setToggles,act,go,onAddEmployee,onCreateTeam}:{page:Page;rows:Employee[];moduleData:any[];moduleLoading:boolean;teams:TeamRecord[];teamLeads:Employee[];onNotify:(message:string)=>void;query:string;setQuery:(s:string)=>void;filter:string;setFilter:(s:string)=>void;selected:Employee|null;setSelected:(e:Employee|null)=>void;tab:string;setTab:(s:string)=>void;toggles:Record<string,boolean>;setToggles:(v:Record<string,boolean>)=>void;act:(s:string)=>void;go:(p:Page)=>void;onAddEmployee:()=>void;onCreateTeam:()=>void}) {
  const [selectedPayrollPeriod,setSelectedPayrollPeriod] = useState<number | null>(null)
  const [payrollRecords,setPayrollRecords] = useState<any[]>([])
  const loadPayrollRecords = async (periodId:number) => {
    try { const records=await api.get<any[]>(`/payroll/periods/${periodId}/records`); setSelectedPayrollPeriod(periodId); setPayrollRecords(records) }
    catch(error) { onNotify(error instanceof Error?error.message:'Unable to load payroll records.') }
  }
  const runPageAction = async () => {
    if (page === 'Employees') { onAddEmployee(); return }
    if (page === 'Teams & Territories') { onCreateTeam(); return }
    if (page === 'Salary & Incentives') {
      try {
        if (tab === 'Employee assignment') {
          const employeeId = Number(window.prompt('Employee profile ID (from Employees API):'))
          if (!Number.isInteger(employeeId) || employeeId <= 0) return
          const structureId = Number(window.prompt('Salary structure ID:'))
          if (!Number.isInteger(structureId) || structureId <= 0) return
          const baseSalary = window.prompt('Base salary amount (INR):')
          if (baseSalary === null || !/^\\d+(\\.\\d{1,2})?$/.test(baseSalary.trim())) return
          const effectiveFrom = window.prompt('Effective from (YYYY-MM-DD):', new Date().toISOString().slice(0,10))
          if (!effectiveFrom) return
          await api.post('/payroll/salary-assignments', {employee_id:employeeId,salary_structure_id:structureId,base_salary:baseSalary,effective_from:effectiveFrom,component_overrides:{}})
          onNotify('Salary assignment created successfully.')
        } else {
          const name = window.prompt('Salary structure name:')
          if (!name?.trim()) return
          const effectiveFrom = window.prompt('Effective from (YYYY-MM-DD):', new Date().toISOString().slice(0,10))
          if (!effectiveFrom) return
          const componentsText = window.prompt('Components JSON array (example: [{"code":"BASIC","name":"Basic","component_type":"earning","calculation_type":"fixed","value":25000}]). Leave blank for no components:', '[]')
          if (componentsText === null) return
          let components:any[]
          try { components = JSON.parse(componentsText) } catch { throw new Error('Components must be valid JSON.') }
          if (!Array.isArray(components)) throw new Error('Components must be a JSON array.')
          await api.post('/payroll/salary-structures', {name:name.trim(),currency:'INR',components,effective_from:effectiveFrom})
          onNotify('Salary structure created successfully.')
        }
        const [structures, assignments] = await Promise.all([api.get<any[]>('/payroll/salary-structures?skip=0&limit=100'),api.get<any[]>('/payroll/salary-assignments?skip=0&limit=100')])
        // Refresh the current module data without changing the page or layout.
        window.location.reload()
      } catch (error) { onNotify(error instanceof Error ? error.message : 'Salary operation failed.') }
      return
    }
    if (page === 'Payroll') {
      try {
        const start = window.prompt('Payroll period start (YYYY-MM-DD):')
        if (!start) return
        const end = window.prompt('Payroll period end (YYYY-MM-DD):', start)
        if (!end) return
        const period = await api.post<{id:number}>('/payroll/periods',{period_start:start,period_end:end})
        const result = await api.post<{created_records:number;skipped:any[]}>('/payroll/periods/'+period.id+'/calculate',{})
        onNotify(`Draft created: ${result.created_records} records; ${result.skipped.length} exceptions to resolve.`)
        window.location.reload()
      } catch(error) { onNotify(error instanceof Error?error.message:'Payroll period creation failed.') }
      return
    }
    if (page === 'Notifications') {
      try { await api.patch('/notifications/read-all', {}); onNotify('All notifications marked as read.'); window.location.reload() }
      catch (error) { onNotify(error instanceof Error ? error.message : 'Unable to update notifications.') }
      return
    }
    if (page === 'Targets') {
      try {
        const name=window.prompt('Target name:')
        if(!name?.trim()) return
        const assignmentType=window.prompt('Assignment type: employee or team','team')
        if(assignmentType!=='employee' && assignmentType!=='team') throw new Error('Assignment type must be employee or team.')
        const assignedId=Number(window.prompt(assignmentType==='employee'?'Employee profile ID:':'Team ID:'))
        if(!Number.isInteger(assignedId)||assignedId<=0) return
        const metric=window.prompt('Metric (use a metric supported by your target policy):','visits')
        if(!metric?.trim()) return
        const targetValue=window.prompt('Target value:')
        if(targetValue===null || !/^\\d+(\\.\\d+)?$/.test(targetValue.trim())) return
        const periodValue=window.prompt('Target period: daily, weekly, monthly, quarterly, or custom','monthly')
        if(!['daily','weekly','monthly','quarterly','custom'].includes(periodValue || '')) throw new Error('Choose daily, weekly, monthly, quarterly, or custom.')
        const startDate=window.prompt('Start date (YYYY-MM-DD):')
        if(!startDate) return
        const endDate=window.prompt('End date (YYYY-MM-DD):')
        if(!endDate) return
        await api.post('/targets',{name:name.trim(),assignment_type:assignmentType,employee_id:assignmentType==='employee'?assignedId:null,team_id:assignmentType==='team'?assignedId:null,metric:metric.trim(),target_value:targetValue,period:periodValue,start_date:startDate,end_date:endDate})
        onNotify('Target created successfully.')
        window.location.reload()
      } catch(error) { onNotify(error instanceof Error?error.message:'Target creation failed.') }
      return
    }
    if (page === 'Reports') { onNotify('Use the report export actions below to download the available CSV reports.'); return }
    act(info.action || page)
  }
  const info=meta[page]; const heading=<PageHeading title={page} subtitle={info.subtitle} action={info.action} onAction={()=>void runPageAction()}>{['Attendance & Leave','Field Visits'].includes(page)&&<select className="control"><option>03 Dec 2026</option><option>02 Dec 2026</option></select>}{page==='Payroll'&&<select className="control"><option>Period: Nov 2026</option><option>Period: Oct 2026</option></select>}</PageHeading>
  const tabs=(items:string[]) => <div className="module-tabs">{items.map(item=><button key={item} className={tab===item?'tab-active':''} onClick={()=>setTab(item)}>{item}</button>)}</div>
  const peopleTable=(compact=false)=><div className="table-scroll"><table><thead><tr><th>EMPLOYEE</th><th>ID</th><th>ROLE</th><th>TEAM / TERRITORY</th><th>REPORTS TO</th><th>JOINED</th><th>FACE PROFILE</th><th>STATUS</th><th/></tr></thead><tbody>{rows.map(e=><tr key={e.id} onClick={()=>setSelected(e)} className={selected?.id===e.id?'selected-row':''}><td><b>{e.name}</b></td><td>{e.id}</td><td>{e.role}</td><td>{e.team}</td><td>{e.lead}</td><td>{e.joined}</td><td><span className="pill green">Enrolled</span></td><td><span className={`pill ${e.status==='Active'?'green':'gray'}`}>{e.status}</span></td><td><button className="btn btn-small" onClick={ev=>{ev.stopPropagation();setSelected(e)}}>Open</button></td></tr>)}</tbody></table></div>
  const simpleTable=(title:string,headers:string[],data:any[][])=><Card className="module-card"><div className="table-scroll"><table><thead><tr>{headers.map(h=><th key={h}>{h}</th>)}</tr></thead><tbody>{data.map((row,i)=><tr key={i} onClick={()=>setSelected(rows[i%rows.length])}>{row.map((cell,j)=><td key={j}>{cell}</td>)}</tr>)}</tbody></table></div></Card>
  const toggleRow=(label:string)=> <div className="setting-row" key={label}><span>{label}</span><button className={`switch ${toggles[label]?'on':''}`} onClick={()=>setToggles({...toggles,[label]:!toggles[label]})} aria-label={`Toggle ${label}`}/></div>
  let body:React.ReactNode
  switch(page){
    case 'Employees': body=<><div className="toolbar"><div className="module-search"><Search size={16}/><input placeholder="Search name, employee ID, phone..." value={query} onChange={e=>setQuery(e.target.value)}/></div><select className="control"><option>Role</option><option>Market Executive</option><option>Team Lead</option></select><select className="control"><option>Team</option><option>Chennai North</option></select><select className="control" value={filter} onChange={e=>setFilter(e.target.value)}><option>All status</option><option>Active</option><option>On leave</option><option>Inactive</option></select><select className="control"><option>Face: any</option><option>Enrolled</option><option>Not enrolled</option></select></div><Card className="module-card">{peopleTable()}<div className="table-footer">Showing {rows.length} loaded records · API page limit 200</div></Card><div className="detail-note">Bulk actions on row selection: Assign Team Lead · Move team · Deactivate. Face profile column shows status only — never the template.</div></> ; break
    case 'Teams & Territories': body=<><div className="split-layout"><Card className="module-card">{simpleTable('', ['Team','Team Lead','Members','Territories','Schedule','Status'],teams.map(team=>[team.name,team.lead,team.members,team.territories,team.schedule,team.status]))}</Card><Card><h2>{teams[0]?.name || 'No teams yet'}</h2><p><b>Team Lead · {teams[0]?.lead || 'Unassigned'}</b><br/>{teams[0]?.members || '0'} members · {teams[0]?.territories || 'No territory'}</p><p>Member names are not supplied by the current team-list API.</p><button className="btn" onClick={()=>act('Add member')}>+ Add member</button><div className="detail-note">Team Leads only see their assigned teams; reassignment changes access immediately.</div></Card></div><div className="split-layout lower-layout"><Card><h2>Territories</h2><MapPlaceholder/></Card><Card><h2>Work schedules</h2><p>Standard field <span className="right-note">9:30–18:30 · grace 15 min</span></p><p>Fri half-day <span className="right-note">9:30–13:30</span></p><p>Holiday calendar 2026 <span className="right-note">14 holidays</span></p></Card></div></>; break
    case 'Attendance & Leave': body=<>{tabs(['Daily attendance','Face exceptions','Corrections','Leave requests','Holidays'])}<div className="detail-note">Live records are read from the METS API. Attendance is view-only here; leave review actions follow the assigned Team Lead workflow.</div><Card className="module-card"><h2>Attendance records ({moduleData.filter((x:any)=>x._kind==='attendance').length})</h2>{simpleTable('', ['Employee','Code','Team','Date','Check-in','Check-out','Approval'],moduleData.filter((x:any)=>x._kind==='attendance').map((a:any)=>[a.employee_name,a.employee_code,a.team_name,a.attendance_date,a.check_in?new Date(a.check_in).toLocaleTimeString():'—',a.check_out?new Date(a.check_out).toLocaleTimeString():'—',a.approval_status||(a.is_approved?'Approved':'Pending')]))}</Card><Card className="module-card"><h2>Leave requests ({moduleData.filter((x:any)=>x._kind==='leave').length})</h2>{simpleTable('', ['Employee profile ID','Leave type','Start date','End date','Reason','Status'],moduleData.filter((x:any)=>x._kind==='leave').map((l:any)=>[l.employee_id,l.leave_type,l.start_date,l.end_date,l.reason,l.status]))}</Card></>; break
    case 'Live Tracking': body=<><div className="toolbar"><div className="module-search"><Search size={16}/><input placeholder="Find employee..." value={query} onChange={e=>setQuery(e.target.value)}/></div><select className="control"><option>Status: all</option><option>Live</option><option>Stale</option></select><select className="control"><option>Team</option><option>Chennai North</option></select><select className="control"><option>Geofence</option><option>Inside</option></select></div><div className="split-layout tracking-layout"><Card className="big-map">{moduleData.length ? <div className="detail-note">Live GPS coordinates are available in the employee list. A geographic map will be shown when a map provider is configured.</div> : <div className="map-placeholder larger"><b>No active GPS locations returned by the API.</b></div>}</Card><div><Card><h2>Live executives ({moduleData.length})</h2>{moduleLoading?<p>Loading live GPS locations…</p>:moduleData.length?moduleData.map((e:any)=><div className="person-row" key={`${e.employee_id}-${e.session_id}`}><b>{e.employee_name}<small>GPS updated · {new Date(e.recorded_at).toLocaleString()}</small></b><span className="pill green">Live</span></div>):<p>No active GPS locations returned by the API.</p>}</Card><Card><h2>{moduleData[0]?.employee_name || 'No active selection'}</h2><p>Last location <b className="right-note">{moduleData[0]?`${moduleData[0].latitude}, ${moduleData[0].longitude}`:'—'}</b></p><p>GPS accuracy <b className="right-note">{moduleData[0]?.accuracy!=null?`±${moduleData[0].accuracy} m`:'—'}</b></p><p>Last update <b className="right-note">{moduleData[0]?new Date(moduleData[0].recorded_at).toLocaleString():'—'}</b></p><button className="btn" onClick={async()=>{if(!moduleData[0])return;try{const history=await api.get<any[]>(`/tracking/history/${moduleData[0].employee_id}`);onNotify(`Loaded ${history.reduce((n:any,s:any)=>n+(s.locations?.length||0),0)} GPS history points.`)}catch(e){onNotify(e instanceof Error?e.message:'Unable to load route history.')}}}>Show route history</button></Card><div className="detail-note">Show accuracy radius with every point; never imply precision GPS doesn't have.</div></div></div></>; break
    case 'Field Visits': body=<>{tabs(['All visits','Submitted','Approved','Rejected','Correction requested'])}<div className="toolbar"><div className="module-search"><Search size={16}/><input placeholder="Search customer, executive..." value={query} onChange={e=>setQuery(e.target.value)}/></div><select className="control"><option>Date range</option></select><select className="control"><option>Team</option></select><select className="control"><option>Team Lead</option></select><select className="control"><option>Status</option><option>Pending</option></select></div><div className="split-layout visit-layout"><Card className="module-card">{simpleTable('', ['Visit ID','Employee user ID','Customer ID','Retailer ID','Visit date','Purpose','Status'],moduleData.map((v:any)=>[v.id,v.employee_user_id,v.customer_id??'—',v.retailer_id??'—',v.visit_date,v.purpose,v.status]))}</Card><Card className="selected-detail"><h2>{moduleData[0]?'Visit #'+moduleData[0].id:'Visit details'} {moduleData[0]&&<span className="pill amber">{moduleData[0].status}</span>}</h2>{moduleData[0]?<><p>Employee user ID <b className="right-note">{moduleData[0].employee_user_id}</b></p><p>Customer ID <b className="right-note">{moduleData[0].customer_id??'—'}</b></p><p>Retailer ID <b className="right-note">{moduleData[0].retailer_id??'—'}</b></p><p>Visit date <b className="right-note">{moduleData[0].visit_date}</b></p><p>Submitted <b className="right-note">{moduleData[0].submitted_at?new Date(moduleData[0].submitted_at).toLocaleString():'—'}</b></p><p>Purpose <b className="right-note">{moduleData[0].purpose}</b></p><p>Notes {moduleData[0].notes||'—'}</p></>:<p>No visit records returned by the API.</p>}<div className="detail-note">Evidence and approval history require their separate authorized endpoints. This admin view is read-only.</div></Card></div></>; break
    case 'Targets': body=<>{tabs(['Assignments','Target plans','Metric types'])}<Card className="module-card"><h2>Targets loaded from METS API ({moduleData.length})</h2>{simpleTable('', ['ID','Name','Metric','Assignment','Employee ID','Team ID','Period','Target','Start','End','Status'],moduleData.map((t:any)=>[t.id,t.name,t.metric,t.assignment_type,t.employee_id??'—',t.team_id??'—',t.period,t.target_value,t.start_date,t.end_date,t.is_active?'Active':'Inactive']))}</Card><div className="detail-note">Target records are live. Creation and updates use the backend target contract; only approved visit metrics currently have progress calculations. Other metric results remain unavailable until their source rules are implemented.</div></>; break
    case 'Performance': body=<>{tabs(['By team','By Team Lead','By employee'])}<Card className="module-card"><h2>Performance summary from METS API</h2>{moduleData.filter((x:any)=>x._kind==='summary').map((x:any)=><div className="mini-stats" key="summary">{[['Employees',x.total_employees],['Teams',x.total_teams],['Active targets',x.total_targets],['Approved visits',x.total_approved_visits]].map(([a,b])=><Card key={String(a)}><span>{a}</span><b>{b??'—'}</b></Card>)}</div>)}</Card><Card className="module-card"><h2>Team performance</h2>{simpleTable('', ['Team','Approved visits'],moduleData.filter((x:any)=>x._kind==='team').map((x:any)=>[x.team_name??x.name??'—',x.approved_visits??x.total_approved_visits??'—']))}</Card><div className="detail-note">The backend currently reports approved-visit totals. Attendance hours, conversion rates, and achievement percentages are not fabricated where no calculation is available.</div></>; break
    case 'Salary & Incentives': body=<>{tabs(['Structures','Employee assignment'])}<Card className="module-card"><h2>Salary structures ({moduleData.filter((x:any)=>x._kind==='structure').length})</h2>{simpleTable('', ['ID','Name','Effective from','Effective to','Components','Status'],moduleData.filter((x:any)=>x._kind==='structure').map((x:any)=>[x.id,x.name??x.structure_name??'—',x.effective_from,x.effective_to??'Open',Array.isArray(x.components)?x.components.length:'—',x.is_active?'Active':'Inactive']))}</Card><Card className="module-card"><h2>Employee salary assignments ({moduleData.filter((x:any)=>x._kind==='assignment').length})</h2>{simpleTable('', ['ID','Employee profile','Structure','Effective from','Effective to','Overrides'],moduleData.filter((x:any)=>x._kind==='assignment').map((x:any)=>[x.id,x.employee_id,x.salary_structure_id,x.effective_from,x.effective_to??'Open',Object.keys(x.component_overrides||{}).length]))}</Card><div className="detail-note">Backend supports salary structures and employee assignments only. Incentive rules, deductions, payroll calculation, approval, payment, and payslip publishing are not available as API workflows, so no sample amounts are shown.</div></>; break
    case 'Payroll': body=<><Card className="module-card"><h2>Payroll periods</h2>{selectedPayrollPeriod!==null&&<button className="btn" onClick={()=>void api.download('/payroll/periods/'+selectedPayrollPeriod+'/report.csv','payroll-'+selectedPayrollPeriod+'.csv').catch(e=>onNotify(e instanceof Error?e.message:'Payroll export failed.'))}>Export selected period CSV</button>}<p>Draft calculation → Team Lead verification → Admin approval → payment recording. Create a period using the page action.</p>{moduleLoading?<p>Loading payroll periods…</p>:simpleTable('', ['ID','Period start','Period end','Status','Created records','Exceptions','Actions'],moduleData.map((p:any)=>[p.id,p.period_start,p.period_end,p.status,p.calculation_summary?.created_records??'Not calculated',p.calculation_summary?.skipped?.length??0,<span className="table-actions"><button className="text-link" onClick={()=>void loadPayrollRecords(p.id)}>View records</button>{p.status==='draft'&&<button className="text-link" onClick={async()=>{try{const result=await api.post<any>(`/payroll/periods/${p.id}/calculate`,{});onNotify(`Created ${result.created_records} payroll records; ${result.skipped.length} exceptions.`);window.location.reload()}catch(e){onNotify(e instanceof Error?e.message:'Calculation failed.')}}}>Calculate</button>}{p.status==='draft'&&<button className="text-link" onClick={async()=>{try{await api.post(`/payroll/periods/${p.id}/approve`,{});onNotify('Payroll period approved.');window.location.reload()}catch(e){onNotify(e instanceof Error?e.message:'Approval failed.')}}}>Approve</button>}</span>]))}</Card>{selectedPayrollPeriod!==null&&<Card className="module-card"><h2>Payroll records · Period #{selectedPayrollPeriod}</h2>{simpleTable('', ['Record','Employee profile','Gross','Net','Verification','Payment','Hold'],payrollRecords.map((r:any)=>[r.id,r.employee_id,`₹${r.gross_pay}`,`₹${r.net_pay}`,r.verification_status,r.payment_status,r.hold_reason||'—']))}{payrollRecords.map((r:any)=><div className="toolbar" key={r.id}><b>Record #{r.id} · Employee #{r.employee_id}</b>{r.payment_status==='unpaid'&&!r.hold_reason&&<button className="btn" onClick={async()=>{const reason=window.prompt('Reason for payment hold:');if(!reason)return;try{await api.post(`/payroll/records/${r.id}/hold`,{reason});await loadPayrollRecords(selectedPayrollPeriod)}catch(e){onNotify(e instanceof Error?e.message:'Hold failed.')}}}>Hold</button>}{r.payment_status==='unpaid'&&r.hold_reason&&<button className="btn" onClick={async()=>{try{await api.delete(`/payroll/records/${r.id}/hold`);await loadPayrollRecords(selectedPayrollPeriod)}catch(e){onNotify(e instanceof Error?e.message:'Hold release failed.')}}}>Release hold</button>}{r.payment_status==='unpaid'&&!r.hold_reason&&<button className="btn" onClick={async()=>{const reference=window.prompt('Unique bank/payment reference:');if(!reference)return;const method=window.prompt('Payment method (bank/UPI/etc.):','bank');if(!method)return;try{await api.post(`/payroll/records/${r.id}/payment`,{amount:r.net_pay,payment_method:method,payment_reference:reference,paid_at:new Date().toISOString()});await loadPayrollRecords(selectedPayrollPeriod);onNotify('Payment recorded.')}catch(e){onNotify(e instanceof Error?e.message:'Payment failed.')}}}>Record payment</button>}{r.payment_status==='paid'&&<button className="btn" onClick={async()=>{const reason=window.prompt('Reason for payment reversal:');if(!reason)return;try{await api.post(`/payroll/records/${r.id}/reverse`,{reason});await loadPayrollRecords(selectedPayrollPeriod)}catch(e){onNotify(e instanceof Error?e.message:'Reversal failed.')}}}>Reverse payment</button>}</div>)}</Card>}<div className="detail-note">Team Lead verification is performed in the Team Lead app. Admin approval is blocked until all generated employee records are verified. Payroll exceptions must be resolved before approval; do not treat skipped employees as paid.</div></>; break
    case 'Reports': body=<><div className="report-tiles"><Card><h2>Employee performance</h2><p>Live employee visit performance for the current month.</p><button className="btn" onClick={()=>void api.download('/reports/employee-performance/export.csv?period=monthly','employee-performance.csv').catch(error=>onNotify(error instanceof Error?error.message:'Employee report export failed.'))}>Export CSV</button></Card><Card><h2>Team performance</h2><p>Live team visit performance for the current month.</p><button className="btn" onClick={()=>void api.download('/reports/team-performance/export.csv?period=monthly','team-performance.csv').catch(error=>onNotify(error instanceof Error?error.message:'Team report export failed.'))}>Export CSV</button></Card></div><Card className="module-card"><h2>Report rows ({moduleData.length})</h2>{simpleTable('', ['Report type','Employee / Team','Visits','Approved','Pending','Rejected'],moduleData.map((x:any)=>[x._kind==='team-report'?'Team':'Employee',x.full_name??x.team_name??x.employee_name??'—',x.total_visits??'—',x.approved_visits??x.total_approved_visits??'—',x.pending_visits??'—',x.rejected_visits??'—']))}</Card><div className="detail-note">CSV exports are supplied by the reports API. PDF, payroll and face-verification reports are not exposed by the current backend.</div></>; break
    case 'Notifications': body=<>{tabs(['Inbox'])}<Card className="module-card"><h2>Notifications ({moduleData.length})</h2>{simpleTable('', ['Title','Message','Type','Created','Read'],moduleData.map((n:any)=>[n.title,n.message,n.notification_type,n.created_at,n.is_read?'Read':'Unread']))}</Card><div className="detail-note">Notifications are loaded from the signed-in admin inbox. Broadcast and notification-rule management are not exposed by the current backend.</div></>; break
    case 'Audit Logs': body=<>{tabs(['All'])}<Card className="module-card"><h2>Immutable audit records ({moduleData.length})</h2>{simpleTable('', ['Time','Actor user ID','Action','Resource','Resource ID','Method','Status','IP'],moduleData.map((x:any)=>[x.created_at??x.timestamp??'—',x.actor_user_id??'—',x.action,x.resource_type,x.resource_id??'—',x.http_method,x.status_code,x.ip_address??'—']))}</Card><div className="detail-note">Read-only records from the backend audit log. Entries cannot be edited or deleted.</div></>; break
    case 'Settings': body=<>{tabs(['Attendance & face','Tracking & privacy','Visit evidence','Roles & permissions','Sessions & security','Company'])}<div className="split-layout">{[0,1,2,3].map((_,i)=><Card key={i}><h2>{['Face authentication (attendance)','Tracking & privacy','Visit evidence rules','Roles & permissions'][i]}</h2>{(i===0?['Require face for check-in and check-out','Liveness check method','Face-match threshold','Max failed attempts, then lock','Face reference retention after exit']:i===1?['Tracking window','Update interval','Location history retention','Tracking consent','Geofence alerts']:i===2?['In-app camera only','Flag GPS accuracy worse than','Max photo size / types','Admin override of approvals']:['Manage employees','Face enrollment','Approve face exception','Approve payroll']).map((s,j)=>((s==='Tracking consent'||s==='Geofence alerts'||s==='In-app camera only')?toggleRow(s):<div className="setting-row" key={s}><span>{s}</span><button className="control" onClick={()=>act(s)}>{i===0?['Mandatory','Challenge-response','[ 0.__ ]','[ 3 ] / [ 15 min ]','[ __ days ]'][j]:i===1?['Check-in → check-out','[ 5 min ]','[ 90 days ]','Enabled','Disabled'][j]:i===2?['Enabled','[ 50 m ]','[ 10 MB ] JPG, PNG','Enabled'][j]:'✓  ·  Configure'}</button></div>))}<div className="detail-note">Thresholds are configurable and logged; privacy / legal review precedes go-live.</div></Card>)}</div></>; break
    case 'My Profile': body=<div className="profile-page"><Card className="profile-summary"><div className="profile-large-avatar">PA</div><div><h2>Priya Admin</h2><p>Administrator · Default company</p><span className="pill green">Active account</span></div></Card><div className="profile-details-grid"><Card><h2>Personal details</h2><div className="profile-detail-row"><span>Full name</span><b>Priya Admin</b></div><div className="profile-detail-row"><span>Work email</span><b>admin@company.com</b></div><div className="profile-detail-row"><span>Phone number</span><b>Not set</b></div></Card><Card><h2>Account details</h2><div className="profile-detail-row"><span>Role</span><b>Administrator</b></div><div className="profile-detail-row"><span>Organization</span><b>Default company</b></div><div className="profile-detail-row"><span>Account status</span><b>Active</b></div></Card></div><div className="detail-note">These are prototype profile details. Connect your user account service to show and update real account information.</div></div>; break
    default: body=<Card><p>Choose a section from the navigation.</p></Card>
  }
  return <>{heading}{body}</>
}
function ChartMini(){return <div className="report-preview chart-placeholder"><span>HORIZONTAL BAR CHART · team vs 100% line</span><div className="bar-row"><i style={{width:'92%'}}/></div><div className="bar-row"><i style={{width:'74%'}}/></div><div className="bar-row"><i style={{width:'48%'}}/></div></div>}
function MapPlaceholder(){return <div className="map-placeholder larger"><div className="map-roads"/><span className="map-marker marker-one"><MapPin size={24} fill="currentColor"/></span><span className="map-marker marker-two"><MapPin size={24} fill="currentColor"/></span><span className="map-marker marker-three"><MapPin size={24} fill="currentColor"/></span><b>Illustrative map · demo data</b></div>}
export default App
