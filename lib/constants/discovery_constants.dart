/// C2 — one shared window for "New members", used by both the Explore
/// filter (explore_filters_component.dart) and the "New" badge
/// (matching/model/user_profile.dart). They used to hardcode the same value
/// independently, which was only accidentally in sync.
const kNewMemberWindow = Duration(days: 7);

/// When someone first switches the age filter on, the range starts this
/// many years either side of their own age.
const kStartingAgeSpread = 5;
