import { View, Text, StyleSheet } from 'react-native';

export default function FidgetScreen() {
  return (
    <View style={styles.container}>
      <Text style={styles.text}>Hello, Veridian</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#0a0612',
    alignItems: 'center',
    justifyContent: 'center',
  },
  text: {
    color: '#d4cce0',
    fontSize: 24,
    fontWeight: '500',
    letterSpacing: 0.5,
  },
});
