---
name: app-development
description: "Use for mobile app development: React Native, Flutter, Expo, native iOS/Android. Trigger on 'mobile app', 'React Native', 'Flutter', 'Expo', 'iOS', 'Android', 'cross-platform', 'app store'."
---

# App Development

Cross-platform and native mobile application development.

## Tech Stack Comparison

```
React Native:  JavaScript/TypeScript, Expo ecosystem, hot reload
Flutter:       Dart, widget-based, compiled native performance
Expo:          Managed React Native, OTA updates, simplified workflow
Native:        Swift/SwiftUI (iOS), Kotlin/Jetpack Compose (Android)
```

## React Native (Expo)

```bash
# Create project
npx create-expo-app@latest MyApp --template tabs
cd MyApp

# Start
npx expo start

# Install packages
npx expo install @react-navigation/native @react-navigation/stack
npx expo install expo-camera expo-location expo-notifications
```

### Component Pattern
```typescript
import { View, Text, StyleSheet, Pressable } from 'react-native';

interface Props {
  title: string;
  onPress: () => void;
}

export function Card({ title, onPress }: Props) {
  return (
    <Pressable
      style={({ pressed }) => [styles.card, pressed && styles.pressed]}
      onPress={onPress}
    >
      <Text style={styles.title}>{title}</Text>
    </Pressable>
  );
}

const styles = StyleSheet.create({
  card: {
    padding: 16,
    borderRadius: 12,
    backgroundColor: '#fff',
    shadowColor: '#000',
    shadowOffset: { width: 0, height: 2 },
    shadowOpacity: 0.1,
    shadowRadius: 8,
    elevation: 3,
  },
  pressed: { opacity: 0.8 },
  title: { fontSize: 18, fontWeight: '600' },
});
```

## Flutter

```dart
import 'package:flutter/material.dart';

class CardWidget extends StatelessWidget {
  final String title;
  final VoidCallback onTap;

  const CardWidget({super.key, required this.title, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Card(
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
      ),
    );
  }
}
```

## Navigation

```typescript
// React Native (React Navigation)
import { NavigationContainer } from '@react-navigation/native';
import { createStackNavigator } from '@react-navigation/stack';

const Stack = createStackNavigator();

function App() {
  return (
    <NavigationContainer>
      <Stack.Navigator>
        <Stack.Screen name="Home" component={HomeScreen} />
        <Stack.Screen name="Details" component={DetailsScreen} />
      </Stack.Navigator>
    </NavigationContainer>
  );
}
```

## Native Features

```typescript
// Camera
import { CameraView, useCameraPermissions } from 'expo-camera';

function CameraScreen() {
  const [permission, requestPermission] = useCameraPermissions();
  if (!permission?.granted) return <Button onPress={requestPermission} title="Grant" />;
  return <CameraView style={{ flex: 1 }} facing="back" />;
}

// Notifications
import * as Notifications from 'expo-notifications';

async function scheduleNotification() {
  await Notifications.scheduleNotificationAsync({
    content: { title: "Reminder", body: "Time to practice!" },
    trigger: { seconds: 60 },
  });
}

// AsyncStorage
import AsyncStorage from '@react-native-async-storage/async-storage';

await AsyncStorage.setItem('user', JSON.stringify({ name: 'Shaheer' }));
const user = JSON.parse(await AsyncStorage.getItem('user') || '{}');
```

## State Management

| Library | Best For |
|---------|----------|
| Zustand | Simple global state |
| Jotai | Atomic state |
| Redux Toolkit | Complex app state |
| React Query | Server state / API cache |
| Riverpod (Flutter) | Reactive state |

## Deployment

```
Expo:        eas build --platform ios / android
React Native: eas submit (App Store + Play Store)
Flutter:     flutter build apk / ios → upload to stores
OTA Updates: eas update (Expo), CodePush (RN)

App Store:   Apple Developer $99/year
Play Store:  Google Play $25 one-time
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Expo | Managed React Native |
| EAS Build | Cloud builds for iOS/Android |
| Expo Go | Test on device instantly |
| Flipper | Debugging tool |
| Reactotron | State inspection |
| Dartpad | Try Flutter in browser |
| Appetize | Test builds in browser |

## Integration Points

| Pair With | For |
|-----------|-----|
| `fullstack-dev` | Backend APIs for mobile |
| `ts-best-practices` | TypeScript in React Native |
| `ui-ux-pro-max` | Mobile UI patterns |
| `api-design` | REST/GraphQL API for mobile |
