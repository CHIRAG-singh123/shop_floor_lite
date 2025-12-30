# Shop Floor Lite - Flutter Application

A comprehensive shop floor management system built with Flutter, featuring offline-first architecture, real-time sync with Firebase, and role-based access control. This application enables operators to capture downtime and maintenance tasks on the shop floor, while supervisors can review and acknowledge alerts in real-time.

## 📱 Features

### 1. Authentication & Roles
- **Firebase Authentication**: Real Firebase authentication with email/password
- **Mock JWT Token**: Challenge requirement - generates and persists a mock JWT string for each user
- **Role Selection on First Login**: Challenge requirement - users toggle between Operator and Supervisor on first login
- **Role-Based Access**: Operator and Supervisor roles with different permissions and features
- **Secure Storage**: User credentials, tokens, and mock JWT stored securely using `flutter_secure_storage`
- **Tenant Isolation**: All data is tenant-scoped for multi-tenant support

### 2. Machine Dashboard
- **Machine List**: View all machines with real-time status indicators
- **Status Types**: RUN (Green), IDLE (Orange), OFF (Grey)
- **Machine Details**: Tap any machine to view details and access features
- **Responsive Grid**: Beautiful card-based layout optimized for all screen sizes
- **Real-time Updates**: Machine status updates automatically from Firebase

### 3. Downtime Capture (Operator Role)
- **Timer Functionality**: Start/stop downtime tracking with live timer display
- **Reason Tree Selection**: Two-level hierarchical reason selection
  - Level 1: Power, Changeover, etc.
  - Level 2: Grid, Internal, Tooling, etc.
- **Photo Attachment**: Capture and compress images (≤200KB) using camera
- **Offline Support**: All downtime events saved locally and synced when online
- **Auto-sync**: Automatic synchronization when connection is detected

### 4. Maintenance Checklist (Operator Role)
- **Task Management**: View tasks by status (Due, Overdue, Done) per machine
- **Task Completion**: Mark tasks complete with mandatory notes
- **Automatic Status**: Tasks automatically marked as overdue based on due date
- **Offline Persistence**: All changes saved locally immediately
- **Sync on Connectivity**: Automatic sync when back online

### 5. Alert Management (Supervisor Role)
- **Real-time Alerts**: Alert stream from Firebase (system alerts + operator alerts)
- **Operator Alerts**: Operators can send emergency alerts to supervisors
- **Status Workflow**: 
  - Created (Red) → Acknowledged (Yellow) → Cleared (Green)
- **Acknowledgment**: Supervisor can acknowledge alerts with audit trail
- **Alert History**: View all alerts with timestamps and status
- **Refresh Functionality**: Manual refresh button to get latest alerts

### 6. Summary Reports (Supervisor Role)
- **Shift Summary Dashboard**: Real-time KPI calculations
- **OEE (Availability)**: (Total Time - Downtime) / Total Time
- **MTTR**: Mean Time To Repair (average downtime duration)
- **Open Alerts**: Count of uncleared alerts
- **Beautiful KPI Cards**: Visual representation of key metrics

### 7. Operator Management (Supervisor Role)
- **Operator List**: View all registered operators
- **Create Operators**: Add new operator accounts
- **Delete Operators**: Remove operator accounts
- **View All Downtime**: See downtime events from all operators
- **View All History**: Comprehensive history view of all operator activities

### 8. History View (Both Roles)
- **Downtime History**: View all downtime events with filters
- **Maintenance History**: View all maintenance task completions
- **Alerts History**: View all alerts with status changes
- **Filtering**: Filter by date range, machine, operator (supervisor only)
- **Refresh Functionality**: Manual refresh to get latest data

### 9. Operator Alerts (Operator Role)
- **Emergency Alerts**: Operators can send alerts to supervisors
- **Alert Types**: Safety, Equipment Failure, Quality Issue, Other
- **Priority Levels**: High, Medium, Low
- **Real-time Delivery**: Alerts appear immediately on supervisor dashboard

## 🏗️ Architecture

### Clean Architecture
The project follows Clean Architecture principles with clear separation of concerns:

```
lib/
├── src/
│   ├── core/              # Shared utilities, theme, constants
│   │   ├── constants/     # App constants and strings
│   │   ├── database/      # Hive storage service
│   │   ├── network/        # API client and connectivity
│   │   ├── sync/           # Sync engine for offline-first
│   │   ├── firebase/       # Firebase service and seeder
│   │   ├── theme/          # App theme and colors
│   │   ├── utils/          # Utility functions
│   │   ├── widgets/        # Reusable widgets
│   │   └── providers/      # Riverpod providers
│   └── features/           # Feature modules
│       ├── auth/           # Authentication
│       ├── dashboard/       # Machine dashboard
│       ├── downtime/        # Downtime capture
│       ├── maintenance/     # Maintenance tasks
│       ├── alerts/          # Alert management
│       ├── operator_alerts/ # Operator alert sending
│       ├── operator_management/ # Operator management
│       ├── history/         # History views
│       └── reports/         # Reports and KPIs
│           └── [domain/data/presentation]
└── main.dart
```

### State Management
- **Riverpod**: Modern, type-safe state management
- **Provider Pattern**: Dependency injection using Riverpod providers
- **Future Providers**: Async data loading with automatic caching

### Offline-First Strategy

#### Sync Engine
The app implements a robust sync engine that ensures data consistency:

1. **Queue System**: All API operations are queued when offline
2. **Automatic Retry**: Failed syncs are retried up to 3 times
3. **Idempotency**: UUIDs generated client-side prevent duplicate submissions
4. **Background Sync**: Periodic sync every 30 seconds when online
5. **Visual Indicators**: 
   - Cloud icon with badge showing pending sync count
   - Offline banner at top of screen
   - Sync status in app bar

#### Data Flow
```
User Action → Local Save → Try Firebase → Success/Queue → Sync Engine → Firebase
```

### Firebase Integration

#### Why Firebase?
Firebase is used as the backend-as-a-service (BaaS) solution for this project because:

1. **Real-time Database**: Firestore provides real-time synchronization across devices
2. **Authentication**: Firebase Auth handles secure user authentication
3. **Offline Support**: Firestore has built-in offline persistence
4. **Scalability**: Firebase automatically scales with your application
5. **No Backend Required**: Eliminates the need for custom backend infrastructure
6. **Multi-platform**: Works seamlessly across Android, iOS, and Web

#### Firebase Services Used
- **Firebase Authentication**: Email/password authentication
- **Cloud Firestore**: NoSQL database for storing all application data
  - Collections: `users`, `machines`, `downtime_events`, `maintenance_tasks`, `alerts`, `operator_alerts`, `reason_trees`
- **Firebase Seeder**: Automatic seeding of initial data (supervisor account, machines, reason trees)

### KPI Logic Explanation

#### OEE (Overall Equipment Effectiveness) Proxy
**Formula**: `(Total Time - Downtime) / Total Time`

- **Purpose**: Measures machine availability during a shift
- **Calculation**: 
  - Total Time = Shift duration (start of day to now)
  - Downtime = Sum of all completed downtime events in the shift
  - Result: Percentage (0-100%) of time machine was available

#### MTTR (Mean Time To Repair)
**Formula**: `Average duration of all downtime events`

- **Purpose**: Measures average time to resolve downtime issues
- **Calculation**:
  - Sum all downtime durations in the shift
  - Divide by number of downtime events
  - Result: Average duration in hours:minutes:seconds format

#### Open Alerts
**Formula**: `Count of alerts with status != Cleared`

- **Purpose**: Tracks unresolved issues requiring attention
- **Calculation**: Simple count of non-cleared alerts
- **Result**: Integer count displayed in reports

## 🚀 Getting Started

### Prerequisites
- Flutter SDK (3.8.1 or higher)
- Dart SDK (3.8.1 or higher)
- Android Studio / VS Code with Flutter extensions
- Android SDK (for Android builds)
- Firebase account (free tier is sufficient)

### Installation Steps

#### 1. Clone the Repository
```bash
git clone <repository-url>
cd shop_floor_lite
```

#### 2. Install Flutter Dependencies
```bash
flutter pub get
```

#### 3. Firebase Setup

**Step 3.1: Create Firebase Project**
1. Go to [Firebase Console](https://console.firebase.google.com/)
2. Click "Add project" or select an existing project
3. Follow the setup wizard:
   - Enter project name (e.g., "shop-floor-lite")
   - Enable/disable Google Analytics (optional)
   - Create the project

**Step 3.2: Enable Authentication**
1. In Firebase Console, go to **Authentication** > **Sign-in method**
2. Enable **Email/Password** authentication
3. Click "Save"

**Step 3.3: Enable Firestore Database**
1. In Firebase Console, go to **Firestore Database**
2. Click "Create database"
3. Choose **Start in test mode** (for development) or **Start in production mode** (for production)
4. Select a location for your database (choose closest to you)
5. Click "Enable"

**Step 3.4: Configure FlutterFire**
1. Install FlutterFire CLI (if not already installed):
   ```bash
   dart pub global activate flutterfire_cli
   ```

2. Configure Firebase for your Flutter project:
   ```bash
   dart pub global run flutterfire_cli:flutterfire configure
   ```

3. Follow the prompts:
   - Select your Firebase project
   - Select platforms (Android, iOS, Web, etc.)
   - The CLI will generate `lib/firebase_options.dart` automatically

**Step 3.5: Set Firestore Security Rules**
1. Go to Firebase Console > Firestore Database > Rules
2. Update rules to allow authenticated users (see `FIREBASE_SETUP.md` for example rules)

#### 4. Run the Application

**For Android:**
```bash
flutter run
```

**For a specific device:**
```bash
flutter devices  # List available devices
flutter run -d <device-id>
```

**For Web (if configured):**
```bash
flutter run -d chrome
```

### Demo Credentials

#### Supervisor Account (Pre-seeded)
- **Email**: `supervisor@demo.com`
- **Password**: `Supervisor@123`
- **Role**: Supervisor
- **Note**: This account is automatically created in Firebase on first app launch. Do not attempt to register as supervisor.

#### Operator Account
- Register any email/password combination
- On first login, users can select between Operator or Supervisor role
- After role selection, the role is persisted and cannot be changed
- All new registrations default to Operator role (supervisor can be selected on first login)

## 📦 Building APK

### Debug APK
```bash
flutter build apk --debug
```
Output: `build/app/outputs/flutter-apk/app-debug.apk`

### Release APK
```bash
flutter build apk --release
```
Output: `build/app/outputs/flutter-apk/app-release.apk`

### Split APKs (for smaller size)
```bash
flutter build apk --split-per-abi
```
This creates separate APKs for:
- `app-armeabi-v7a-release.apk` (32-bit)
- `app-arm64-v8a-release.apk` (64-bit)
- `app-x86_64-release.apk` (x86_64)

### Android Configuration
The app is configured for:
- **Min SDK**: 21 (Android 5.0)
- **Target SDK**: Latest stable
- **Package**: `com.limelightit.shop_floor_lite`

## 📦 Dependencies

### Core Dependencies
- `flutter_riverpod`: State management
- `go_router`: Declarative routing
- `hive_flutter`: Local NoSQL database
- `connectivity_plus`: Network connectivity checking
- `flutter_secure_storage`: Secure credential storage

### Firebase Dependencies
- `firebase_core`: Firebase initialization
- `firebase_auth`: Authentication
- `cloud_firestore`: NoSQL database

### Feature Dependencies
- `image_picker`: Camera/gallery image selection
- `flutter_image_compress`: Image compression (≤200KB)
- `uuid`: Unique ID generation
- `intl`: Date/time formatting

## 🎨 UI/UX Features

- **Material Design 3**: Modern, beautiful UI
- **Responsive Layout**: Works on all Android device sizes
- **Dark/Light Theme Support**: (Light theme implemented)
- **Smooth Animations**: Flutter's built-in animations
- **Loading States**: Shimmer effects and progress indicators
- **Error Handling**: User-friendly error messages
- **Offline Indicators**: Clear visual feedback for connectivity
- **Refresh Buttons**: Manual refresh functionality on key screens

## 🔒 Security

- **Secure Storage**: Sensitive data (tokens, credentials) stored securely
- **Tenant Isolation**: All data scoped by tenant_id
- **Input Validation**: Form validation on all user inputs
- **Image Compression**: Prevents large file uploads
- **Firebase Security Rules**: Firestore rules protect data access

## 📱 Testing

### Manual Testing Checklist
- [ ] Login with any email
- [ ] Select role (Operator/Supervisor)
- [ ] View machine dashboard
- [ ] Start/end downtime with reason selection
- [ ] Add photo to downtime event
- [ ] Complete maintenance tasks
- [ ] Send operator alert (Operator)
- [ ] View and acknowledge alerts (Supervisor)
- [ ] View reports and KPIs
- [ ] Test offline functionality
- [ ] Verify sync when coming back online
- [ ] Test refresh buttons on all screens

## 🐛 Known Issues & Limitations

- Alert Generation: System alerts generated every 30 seconds (configurable)
- Image Storage: Images stored as Base64 in Firestore (consider Firebase Storage for production)
- Sync Interval: Fixed 30-second sync interval (configurable)
- Offline Alerts: Operator alerts created offline may not immediately appear in supervisor view until sync

## 🔮 Future Enhancements

- Real backend API integration (if needed)
- Push notifications for alerts
- Advanced analytics and charts
- Multi-language support
- Biometric authentication
- Export reports to PDF/Excel
- Machine status history graphs
- Real-time machine status updates via Firebase streams

## 📄 License

This project is created for assignment purposes.

## 👨‍💻 Development

### Code Structure
- **Feature-First**: Each feature is self-contained
- **SOLID Principles**: Clean, maintainable code
- **Null Safety**: Full null safety enabled
- **Type Safety**: Strong typing throughout

### Contributing
1. Follow Flutter style guide
2. Write meaningful commit messages
3. Test on multiple device sizes
4. Ensure offline functionality works
5. Test Firebase integration

## 📞 Support

For issues or questions, please refer to the assignment documentation or check `FIREBASE_SETUP.md` for Firebase configuration help.

---

**Built with ❤️ using Flutter and Firebase**
