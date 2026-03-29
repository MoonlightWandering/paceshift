enum UserState { onTrack, slipping, disengaged, returning }

UserState userStateFromString(String s) {
  switch (s) {
    case 'ON_TRACK':
      return UserState.onTrack;
    case 'SLIPPING':
      return UserState.slipping;
    case 'DISENGAGED':
      return UserState.disengaged;
    case 'RETURNING':
      return UserState.returning;
    default:
      return UserState.onTrack;
  }
}

String userStateToString(UserState s) {
  switch (s) {
    case UserState.onTrack:
      return 'ON_TRACK';
    case UserState.slipping:
      return 'SLIPPING';
    case UserState.disengaged:
      return 'DISENGAGED';
    case UserState.returning:
      return 'RETURNING';
  }
}
