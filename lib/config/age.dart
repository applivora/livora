/// Youngest age allowed to post a flatmate request or take the Vibe Check.
const kMinFlatmateAge = 16;

/// Under this age the 16–17 safeguards apply.
const kAdultAge = 18;

bool isMinorAge(int age) => age < kAdultAge;
