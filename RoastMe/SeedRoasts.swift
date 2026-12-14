/// Offline roast bank so the app is funny even before Groq refills it.
enum SeedRoasts {
    static let all: [Roast] = bank.flatMap { tier, lines in lines.map { Roast(text: $0, tier: tier) } } + AppRoasts.all

    private static let bank: [(Tier, [String])] = [
        (.light, [
            "Back already? Your thumb clearly missed you.",
            "Just checking? Sure. And I'm just a calculator.",
            "You opened this app before you opened your eyes.",
            "Five minutes, you said. The app heard five hours.",
            "Your thumb has done more cardio today than you have.",
            "Ah yes, the classic quick look. A timeless lie.",
            "Productivity called. It went straight to voicemail.",
            "Morning scroll speedrun, any percent. Impressive, honestly.",
        ]),
        (.sarcastic, [
            "Back again? Even the algorithm is starting to worry about you.",
            "You've refreshed this feed more than your skills.",
            "Wow, a fresh new feed. Exactly like the last nine.",
            "Your to-do list just filed a missing persons report.",
            "You call this a break. Your work calls it a lifestyle.",
            "Another visit? At this point you should be paying rent.",
            "Your screen time report should come with a therapist.",
            "Reels at work again? Bold strategy for someone with a manager.",
        ]),
        (.brutal, [
            "Your phone has seen you more than your parents have this year.",
            "You opened this so fast, your thumb has better reflexes than your career.",
            "Your attention span just filed for bankruptcy.",
            "Even your battery wants a break from you.",
            "You've scrolled a marathon today and still went nowhere.",
            "Strangers' vacations are getting more of your life than you are.",
            "You're not addicted. You're a full-time unpaid content tester.",
            "Your goals called. They've moved on and found someone else.",
        ]),
        (.unhinged, [
            "I'm not even mad. I'm just tired. So, so tired.",
            "Open it again. Go on. I'll just scream into the void.",
            "Thirty-plus opens. I'm calling your thumb's lawyer.",
            "I have roasted you all day. I have nothing left. Only static.",
            "Your thumb has unionized and it's demanding hazard pay.",
            "At this point the app should be roasting me for enabling you.",
            "I'm writing your biography. It's one word long. Scroll.",
            "Congratulations, you reached the end of the internet. Again.",
        ]),
        (.night, [
            "It's past midnight. Even the influencers are asleep.",
            "You said just five minutes in 2019.",
            "Sleep is free, and you still can't afford it.",
            "Your bed is right there. It's literally under you.",
            "Tomorrow-you just sent a strongly worded complaint.",
            "Nothing good happens on a feed after midnight.",
            "The owls are judging you. The owls.",
            "Three a.m. scroll club. Population: you, and regret.",
        ]),
    ]
}
