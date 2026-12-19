import 'package:get/get.dart';

/// All UI text in English and Hindi. Use `'key'.tr`, or
/// `'key'.trParams({'name': value})` for text with `@name` placeholders.
///
/// Game names, goals and publishers come from the catalog and are not
/// translated here. test/translations_test.dart checks that every key used
/// in lib/ exists in both languages.
class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {'en_US': en, 'hi_IN': hi};

  static const Map<String, String> en = {
    // Common
    'common.guest': 'Guest',
    'common.player': 'Player',
    'common.today': 'Today',
    'common.yesterday': 'Yesterday',
    'common.cancel': 'Cancel',
    'common.try_again': 'Something went wrong. Please try again.',
    'snack.error': 'Something went wrong',
    'snack.success': 'Success',
    'snack.info': 'Heads up',

    // Splash, onboarding, login
    'splash.tagline': 'Play games. Earn rewards.',
    'onboarding.skip': 'Skip',
    'onboarding.next': 'Next',
    'onboarding.start': 'Get started',
    'onboarding.discover.title': 'Discover new games',
    'onboarding.discover.body':
        'Pick from fresh games by real publishers. New ones every week.',
    'onboarding.goals.title': 'Reach fun goals',
    'onboarding.goals.body':
        'Play for a few minutes, clear levels, collect gems. Every goal pays.',
    'onboarding.wallet.title': 'Get paid to UPI',
    'onboarding.wallet.body':
        'Rewards land in your wallet instantly. Withdraw to UPI from ₹30.',
    'login.title': 'Welcome to Testora Pro',
    'login.subtitle':
        'Play games, reach goals\nand earn rewards in your wallet.',
    'login.google': 'Continue with Google',
    'login.signing_in': 'Signing in...',
    'login.guest': 'Try the demo without signing in',
    'login.terms': 'By continuing you agree to our Terms & Privacy Policy.',
    'login.failed': 'Could not sign in. Please try again.',
    'auth.unavailable':
        'Google sign-in is not available right now. Please try again later.',
    'auth.no_token': 'Google did not return an ID token.',
    'auth.google_failed': 'Google sign-in failed.',
    'auth.offline': 'No internet connection. Please try again.',
    'auth.disabled': 'This account has been disabled.',
    'auth.exists': 'An account already exists with this email.',
    'auth.too_many': 'Too many attempts. Please wait and try again.',
    'auth.failed': 'Sign-in failed. Please try again.',

    // Home
    'home.hello': 'Hi @name 👋',
    'home.wallet_balance': 'Wallet balance',
    'home.history': 'History',
    'home.today_line': 'Today: @amount from @count goals',
    'home.today_line_one': 'Today: @amount from 1 goal',
    'home.featured': 'Featured',
    'home.earn_up_to': 'Earn up to @amount',
    'home.all': 'All',
    'home.continue': 'Continue playing',
    'home.new_games': 'New games for you',
    'home.completed': 'Completed',
    'home.progress_line': '@done/@total goals · @earned of @reward earned',
    'home.new_line': '@count goals · earn up to @amount',
    'home.claim_badge': '@count to claim',
    'home.today_goal_line': 'Today: @goal',
    'home.next_tomorrow': 'Next goal unlocks tomorrow',
    'checkin.title': 'Daily check-in',
    'checkin.claim': 'Check in & get @amount',
    'checkin.done': 'Checked in! Come back tomorrow for more.',
    'reward.collected': 'Reward collected!',
    'reward.checkin': 'Day @day check-in bonus',
    'reward.added': 'Added to wallet · Balance @balance',
    'reward.balance_left': 'Balance left: @balance',
    'reward.tap': 'Tap anywhere to continue',
    'tag.hot': 'HOT',
    'tag.new': 'NEW',
    'tag.high_reward': 'HIGH REWARD',

    // Game
    'game.goals': 'Goals',
    'game.earned': 'Earned',
    'game.of_total': 'of @amount',
    'game.goals_done': '@done of @total goals done',
    'game.install': 'Install from Play Store',
    'game.checking_install': 'Checking install...',
    'game.installed_title': 'Installed',
    'game.installed_body': '@name is installed. Play it to complete the goals.',
    'game.installed_note':
        'Installed. One goal unlocks each day: play today\'s goal, then '
        'check your progress.',
    'game.all_done': 'All goals done. Great playing!',
    'game.locked': 'Install first',
    'game.upcoming': 'Coming up',
    'game.unlocks_in': 'Unlocks in @time',
    'game.done_today': 'Today\'s goal done!',
    'game.next_in': 'The next goal unlocks in @time.',
    'game.one_a_day': '1 goal a day',
    'game.today_goal': 'TODAY',
    'time.hm': '@hours h @minutes min',
    'time.m': '@minutes min',
    'game.start': 'Start',
    'game.check': 'Check progress',
    'game.claim': 'Claim @amount',
    'game.earned_label': 'Earned',
    'game.goal_reached': 'Goal reached. Claim your reward!',
    'game.keep_playing': '@value of @target @unit so far. Keep playing!',
    'game.fair_play':
        'Progress is confirmed with the game publisher. Rewards are for '
        'playing only, never for installs, ratings or reviews.',
    'game.demo_note': 'Demo: installs and progress are simulated.',
    'game.tracking_soon':
        'Progress tracking is being set up. Rewards open when it is ready.',

    // Wallet
    'wallet.title': 'Wallet',
    'wallet.available': 'Available balance',
    'wallet.transactions': 'Transactions',
    'wallet.to_withdraw': '@left more to reach the @min withdrawal minimum',
    'wallet.ready_to_withdraw': 'You can withdraw now!',
    'wallet.withdraw': 'Withdraw to UPI',
    'wallet.withdraw_min': 'Withdraw from @min',
    'wallet.empty_title': 'No transactions yet',
    'wallet.empty_body': 'Reach goals in games to add money to your wallet.',
    'wallet.find_games': 'Find games',
    'withdraw.title': 'Withdraw to UPI',
    'withdraw.body': 'Your full balance of @amount will be sent.',
    'withdraw.upi_label': 'UPI ID',
    'withdraw.upi_required': 'Enter your UPI ID.',
    'withdraw.upi_invalid': 'That doesn\'t look like a UPI ID (name@bank).',
    'withdraw.demo_note': 'Demo: no money is sent.',
    'withdraw.manual_note':
        'Our team checks every request and pays it by UPI. It is not instant.',
    'withdraw.confirm': 'Withdraw',
    'withdraw.success_title': 'Withdrawal requested',
    'withdraw.success_body': '@amount is on its way to @upi.',
    'tx.daily_bonus': 'Daily check-in',
    'tx.day': 'Day @day',
    'tx.withdrawal': 'Withdrawal',
    'tx.refund': 'Withdrawal returned',
    'tx.balance': 'Bal @amount',

    // Plans
    'plan.title': 'Tester plans',
    'plan.become_tester': 'Become a paid tester',
    'plan.tester': '@name tester',
    'plan.active_until': 'Active until @date',
    'plan.offer_until': '@percent% off the @name plan until @date',
    'plan.pitch': 'Join a monthly plan for higher task rewards',
    'plan.usage': '@earned of the @limit monthly limit earned',
    'plan.usage_full': 'You reached the @limit monthly limit',
    'plan.earn_up_to': 'Earn up to @amount a month',
    'plan.rate': '@times task rewards: a @normal task pays @reward',
    'plan.offer_line': '@percent% off until @date, then @price a month',
    'plan.off_badge': '@percent% OFF',
    'plan.per_month': 'per month',
    'plan.choose': 'Choose @name',
    'plan.current': 'Your plan',
    'plan.lower': 'Available when your current plan ends',
    'plan.continue': 'Continue to pay @price',
    'plan.line_until': 'Active until',
    'plan.line_rate': 'Task rewards',
    'plan.line_limit': 'Most you can earn from tasks',
    'plan.replaces':
        'This replaces your @name plan today. A new month and a new earning '
        'limit start now.',
    'plan.terms':
        'Earnings are not guaranteed: you are paid only for tasks you finish, '
        'up to the plan limit. Plans never renew or charge you automatically.',
    'plan.demo_note': 'Demo: payments are not checked.',
    'pay.checkout': 'Checkout',
    'pay.plan_line': '@name tester plan, 1 month',
    'pay.expires_in': 'QR code expires in @time',
    'pay.last_check': 'Checking for your payment…',
    'pay.open_app': 'Pay with a UPI app',
    'pay.no_app': 'No UPI app opened. Scan the QR code from another phone.',
    'pay.paying_to': 'Paying to',
    'pay.order_id': 'Order ID',
    'pay.copied': 'Order ID copied.',
    'pay.waiting': 'Waiting for your payment',
    'pay.waiting_body': 'This page updates by itself. Keep it open.',
    'pay.success': 'Payment received',
    'pay.success_body': '@amount paid. Starting your @name plan…',
    'pay.leave_title': 'Leave this payment?',
    'pay.leave_body':
        'If you have already paid, keep waiting. Your plan starts once the '
        'payment is confirmed.',
    'pay.cancel_txn': 'Cancel transaction',
    'pay.wait': 'Keep waiting',
    'pay.time_left': 'Time left',
    'pay.cancelled': 'Transaction cancelled.',
    'pay.footer':
        'Paid by UPI. Your plan starts once the payment is confirmed.',
    'pay.amount': 'Amount',
    'pay.offer': '@percent% off @price',
    'pay.scan': 'Scan and pay',
    'pay.sign_in': 'Sign in with Google to get your payment QR code.',
    'pay.offline': 'Couldn\'t reach the payment server. Check your connection.',
    'pay.failed': 'Couldn\'t load the QR code. Please try again.',
    'pay.rejected':
        'The payment server didn\'t accept your sign-in. Sign out, sign in '
        'again, then retry.',
    'pay.too_many':
        'You have too many unpaid QR codes. Wait 3 minutes, then try again.',
    'pay.expired': 'This QR code has expired. Get a new one to pay.',
    'pay.retry': 'Try again',
    'plan.joined_title': 'You are a @name tester!',
    'plan.joined_body': 'Higher task rewards are on until @date.',
    'plan.limit_reached':
        'You reached this month\'s earning limit. Move to a higher plan, or '
        'claim when your next month starts.',
    'plan.limit_partial':
        'Only @left of your monthly limit is left. Claiming now pays @left '
        'instead of @reward.',
    'plan.see_plans': 'See plans',

    // Refer and earn
    'refer.title': 'Refer & earn',
    'refer.hero': 'Invite friends, earn @reward each',
    'refer.hero_body':
        'Your friend gets @bonus too. You both get paid when they finish '
        'their first goal.',
    'refer.your_code': 'Your invite code',
    'refer.copy': 'Copy',
    'refer.code_copied': 'Invite code copied.',
    'refer.whatsapp': 'WhatsApp',
    'refer.copy_link': 'Copy link',
    'refer.link_copied': 'Invite message and link copied.',
    'refer.message':
        'Play games and earn rewards on Testora Pro! Sign up with my code @code '
        'and get @bonus after your first goal: @link',
    'refer.stat_joined': 'Friends joined',
    'refer.stat_earned': 'Earned',
    'refer.stat_month': 'Rewarded this month',
    'refer.month_value': '@count/@cap',
    'refer.how': 'How it works',
    'refer.step1': 'Share your link or code with friends.',
    'refer.step2':
        'They sign up on the website or in the Android app and add your code.',
    'refer.step3':
        'When they finish their first goal, you get @reward and they get '
        '@bonus.',
    'refer.have_code': 'Have an invite code?',
    'refer.code_hint': 'Code or invite link',
    'refer.paste': 'Paste',
    'refer.apply': 'Apply',
    'refer.remove': 'Remove code',
    'refer.used_code': 'You joined with code @code',
    'refer.welcome_pending': 'Claim any goal to get your @bonus welcome bonus.',
    'refer.welcome_paid': 'Welcome bonus of @bonus received.',
    'refer.code_applied_title': 'Invite code added',
    'refer.code_applied': 'Claim a goal to get your @bonus welcome bonus.',
    'refer.err_invalid': 'That isn\'t a Testora Pro invite code.',
    'refer.err_own': 'You can\'t use your own code.',
    'refer.err_used': 'You have already used an invite code.',
    'refer.err_late':
        'Invite codes can only be added in the first @days days after '
        'signing up.',
    'refer.friends': 'Your friends',
    'refer.no_friends': 'No friends yet. Share your link to get started.',
    'refer.status_waiting': 'Waiting for their first goal',
    'refer.status_rewarded': '@amount earned',
    'refer.status_capped': 'Monthly limit reached',
    'refer.capped_body':
        'Only @cap friends a month earn you a reward. This one joined after '
        'that.',
    'refer.joined_on': 'Joined @date',
    'refer.demo_add': 'Add demo friend',
    'refer.demo_goal': 'Finish goal',
    'refer.friend_reward_title': 'Friend bonus!',
    'refer.friend_reward_caption': '@name finished their first goal',
    'refer.card_title': 'Invite friends, get @reward each',
    'refer.card_body': 'Your friends get @bonus too',
    'refer.terms':
        'One level only: you earn for friends you invite, never for their '
        'friends. Rewards follow playing, never buying a plan. Up to @cap '
        'rewarded friends a month. Fake or duplicate accounts lose their '
        'rewards.',
    'refer.demo_note':
        'Demo: any well-formed code is accepted, and friends are simulated.',
    'login.invited': 'Invited with code @code',
    'login.invited_body': 'You get @bonus after your first goal.',
    'login.code_sheet_body':
        'Paste the link or code your friend sent you. You get @bonus after '
        'your first goal.',
    'login.get_app': 'Get the Android app',
    'login.get_app_body': 'Play on your phone with the Testora Pro app.',
    'login.get_app_code':
        'Your invite link is copied when you download. Paste it on the '
        'app\'s sign-in screen.',
    'login.download': 'Download',
    'login.open_app': 'Open in app',
    'login.code_copied':
        'Invite link copied. In the app, tap "Have an invite code?" and '
        'paste it.',
    'tx.referral': 'Referral bonus',
    'tx.referral_friend': '@name joined with your code',
    'tx.referral_welcome': 'Welcome bonus · code @code',
    'reward.welcome_too': '+@bonus welcome bonus too · Balance @balance',

    // Profile
    'profile.title': 'Profile',
    'profile.guest_mode': 'Guest mode',
    'profile.account_id': 'Account ID: @id',
    'profile.id_copied': 'Account ID copied.',
    'profile.total_earned': 'Total earned',
    'profile.goals_completed': 'Goals completed',
    'profile.games_played': 'Games played',
    'profile.streak': 'Check-in streak',
    'profile.days': '@count days',
    'profile.days_one': '1 day',
    'profile.language': 'Language',
    'profile.demo_tools': 'Demo tools',
    'profile.reset_title': 'Reset demo progress',
    'profile.reset_body':
        'This clears your wallet, plan, goals and streak and restores the sample '
        'data.',
    'profile.reset': 'Reset',
    'profile.reset_done': 'Demo progress reset.',
    'profile.replay_intro': 'Show the intro again',
    'profile.sign_out': 'Sign out',
  };

  static const Map<String, String> hi = {
    // Common
    'common.guest': 'मेहमान',
    'common.player': 'खिलाड़ी',
    'common.today': 'आज',
    'common.yesterday': 'कल',
    'common.cancel': 'रद्द करें',
    'common.try_again': 'कुछ गलत हो गया। कृपया फिर से कोशिश करें।',
    'snack.error': 'कुछ गलत हो गया',
    'snack.success': 'हो गया',
    'snack.info': 'ध्यान दें',

    // Splash, onboarding, login
    'splash.tagline': 'गेम खेलें। इनाम पाएं।',
    'onboarding.skip': 'छोड़ें',
    'onboarding.next': 'आगे',
    'onboarding.start': 'शुरू करें',
    'onboarding.discover.title': 'नए गेम खोजें',
    'onboarding.discover.body':
        'असली पब्लिशर्स के नए गेम चुनें। हर हफ्ते नए गेम।',
    'onboarding.goals.title': 'मज़ेदार लक्ष्य पूरे करें',
    'onboarding.goals.body':
        'कुछ मिनट खेलें, लेवल पार करें, जेम्स जमा करें। हर लक्ष्य पर इनाम।',
    'onboarding.wallet.title': 'UPI पर पैसे पाएं',
    'onboarding.wallet.body':
        'इनाम तुरंत वॉलेट में आता है। ₹30 से UPI पर निकालें।',
    'login.title': 'Testora Pro में आपका स्वागत है',
    'login.subtitle': 'गेम खेलें, लक्ष्य पूरे करें\nऔर वॉलेट में इनाम कमाएं।',
    'login.google': 'Google से जारी रखें',
    'login.signing_in': 'साइन इन हो रहा है...',
    'login.guest': 'बिना साइन इन के डेमो देखें',
    'login.terms': 'जारी रखकर आप हमारी शर्तें और गोपनीयता नीति मानते हैं।',
    'login.failed': 'साइन इन नहीं हो सका। कृपया फिर से कोशिश करें।',
    'auth.unavailable':
        'Google साइन इन अभी उपलब्ध नहीं है। कृपया बाद में कोशिश करें।',
    'auth.no_token': 'Google ने ID टोकन नहीं दिया।',
    'auth.google_failed': 'Google साइन इन विफल रहा।',
    'auth.offline': 'इंटरनेट कनेक्शन नहीं है। कृपया फिर से कोशिश करें।',
    'auth.disabled': 'यह खाता बंद कर दिया गया है।',
    'auth.exists': 'इस ईमेल से पहले से एक खाता है।',
    'auth.too_many': 'बहुत ज़्यादा कोशिशें। थोड़ा रुककर फिर कोशिश करें।',
    'auth.failed': 'साइन इन विफल रहा। कृपया फिर से कोशिश करें।',

    // Home
    'home.hello': 'नमस्ते @name 👋',
    'home.wallet_balance': 'वॉलेट बैलेंस',
    'home.history': 'इतिहास',
    'home.today_line': 'आज: @count लक्ष्यों से @amount',
    'home.today_line_one': 'आज: 1 लक्ष्य से @amount',
    'home.featured': 'खास गेम',
    'home.earn_up_to': '@amount तक कमाएं',
    'home.all': 'सभी',
    'home.continue': 'खेलना जारी रखें',
    'home.new_games': 'आपके लिए नए गेम',
    'home.completed': 'पूरे हुए',
    'home.progress_line': '@done/@total लक्ष्य · @reward में से @earned कमाए',
    'home.new_line': '@count लक्ष्य · @amount तक कमाएं',
    'home.claim_badge': '@count लेने हैं',
    'home.today_goal_line': 'आज: @goal',
    'home.next_tomorrow': 'अगला लक्ष्य कल खुलेगा',
    'checkin.title': 'रोज़ाना चेक-इन',
    'checkin.claim': 'चेक-इन करें और @amount पाएं',
    'checkin.done': 'चेक-इन हो गया! और इनाम के लिए कल आएं।',
    'reward.collected': 'इनाम मिल गया!',
    'reward.checkin': 'दिन @day का चेक-इन बोनस',
    'reward.added': 'वॉलेट में जुड़ा · बैलेंस @balance',
    'reward.balance_left': 'बचा बैलेंस: @balance',
    'reward.tap': 'आगे बढ़ने के लिए कहीं भी टैप करें',
    'tag.hot': 'हॉट',
    'tag.new': 'नया',
    'tag.high_reward': 'बड़ा इनाम',

    // Game
    'game.goals': 'लक्ष्य',
    'game.earned': 'कमाए',
    'game.of_total': '@amount में से',
    'game.goals_done': '@total में से @done लक्ष्य पूरे',
    'game.install': 'Play Store से इंस्टॉल करें',
    'game.checking_install': 'इंस्टॉल जांच रहे हैं...',
    'game.installed_title': 'इंस्टॉल हो गया',
    'game.installed_body':
        '@name इंस्टॉल हो गया। लक्ष्य पूरे करने के लिए खेलें।',
    'game.installed_note':
        'इंस्टॉल हो गया। हर दिन एक लक्ष्य खुलता है: आज का लक्ष्य खेलें, फिर '
        'अपनी प्रगति देखें।',
    'game.all_done': 'सभी लक्ष्य पूरे। बहुत बढ़िया खेले!',
    'game.locked': 'पहले इंस्टॉल करें',
    'game.upcoming': 'आगे आएगा',
    'game.unlocks_in': '@time में खुलेगा',
    'game.done_today': 'आज का लक्ष्य पूरा!',
    'game.next_in': 'अगला लक्ष्य @time में खुलेगा।',
    'game.one_a_day': 'रोज़ 1 लक्ष्य',
    'game.today_goal': 'आज',
    'time.hm': '@hours घंटे @minutes मिनट',
    'time.m': '@minutes मिनट',
    'game.start': 'शुरू करें',
    'game.check': 'प्रगति देखें',
    'game.claim': '@amount लें',
    'game.earned_label': 'कमा लिया',
    'game.goal_reached': 'लक्ष्य पूरा हुआ। अपना इनाम लें!',
    'game.keep_playing': 'अब तक @target में से @value @unit। खेलते रहें!',
    'game.fair_play':
        'प्रगति की पुष्टि गेम पब्लिशर से होती है। इनाम सिर्फ खेलने के लिए '
        'है, इंस्टॉल, रेटिंग या रिव्यू के लिए कभी नहीं।',
    'game.demo_note': 'डेमो: इंस्टॉल और प्रगति नकली हैं।',
    'game.tracking_soon':
        'प्रगति ट्रैकिंग तैयार की जा रही है। तैयार होते ही इनाम खुल जाएँगे।',

    // Wallet
    'wallet.title': 'वॉलेट',
    'wallet.available': 'उपलब्ध बैलेंस',
    'wallet.transactions': 'लेन-देन',
    'wallet.to_withdraw': '@min की न्यूनतम निकासी के लिए @left और चाहिए',
    'wallet.ready_to_withdraw': 'अब आप पैसे निकाल सकते हैं!',
    'wallet.withdraw': 'UPI पर निकालें',
    'wallet.withdraw_min': '@min से निकासी',
    'wallet.empty_title': 'अभी कोई लेन-देन नहीं',
    'wallet.empty_body':
        'वॉलेट में पैसे जोड़ने के लिए गेम में लक्ष्य पूरे करें।',
    'wallet.find_games': 'गेम खोजें',
    'withdraw.title': 'UPI पर निकालें',
    'withdraw.body': 'आपका पूरा बैलेंस @amount भेजा जाएगा।',
    'withdraw.upi_label': 'UPI ID',
    'withdraw.upi_required': 'अपनी UPI ID डालें।',
    'withdraw.upi_invalid': 'यह UPI ID नहीं लगती (name@bank)।',
    'withdraw.demo_note': 'डेमो: कोई पैसा नहीं भेजा जाता।',
    'withdraw.manual_note':
        'हमारी टीम हर अनुरोध जाँचकर UPI से भुगतान करती है। यह तुरंत नहीं होता।',
    'withdraw.confirm': 'निकालें',
    'withdraw.success_title': 'निकासी का अनुरोध भेजा गया',
    'withdraw.success_body': '@amount, @upi पर भेजा जा रहा है।',
    'tx.daily_bonus': 'रोज़ाना चेक-इन',
    'tx.day': 'दिन @day',
    'tx.withdrawal': 'निकासी',
    'tx.refund': 'निकासी वापस',
    'tx.balance': 'बैलेंस @amount',

    // Plans
    'plan.title': 'टेस्टर प्लान',
    'plan.become_tester': 'पेड टेस्टर बनें',
    'plan.tester': '@name टेस्टर',
    'plan.active_until': '@date तक चालू',
    'plan.offer_until': '@name प्लान पर @date तक @percent% की छूट',
    'plan.pitch': 'ज़्यादा इनाम के लिए मासिक प्लान लें',
    'plan.usage': '@limit की मासिक सीमा में से @earned कमाए',
    'plan.usage_full': 'आपकी @limit की मासिक सीमा पूरी हो गई',
    'plan.earn_up_to': 'महीने में @amount तक कमाएं',
    'plan.rate': '@times इनाम: @normal के टास्क पर @reward',
    'plan.offer_line': '@date तक @percent% की छूट, फिर @price महीना',
    'plan.off_badge': '@percent% छूट',
    'plan.per_month': 'प्रति माह',
    'plan.choose': '@name चुनें',
    'plan.current': 'आपका प्लान',
    'plan.lower': 'मौजूदा प्लान खत्म होने पर ले सकते हैं',
    'plan.continue': '@price भुगतान के लिए आगे बढ़ें',
    'plan.line_until': 'कब तक चालू',
    'plan.line_rate': 'टास्क इनाम',
    'plan.line_limit': 'टास्क से अधिकतम कमाई',
    'plan.replaces':
        'यह आज आपके @name प्लान की जगह ले लेगा। नया महीना और नई कमाई सीमा '
        'अभी से शुरू होगी।',
    'plan.terms':
        'कमाई की गारंटी नहीं है: आपको सिर्फ पूरे किए गए टास्क के पैसे मिलते '
        'हैं, प्लान की सीमा तक। प्लान अपने आप रिन्यू नहीं होता और पैसे नहीं '
        'कटते।',
    'plan.demo_note': 'डेमो: भुगतान की जांच नहीं होती।',
    'pay.checkout': 'चेकआउट',
    'pay.plan_line': '@name टेस्टर प्लान, 1 महीना',
    'pay.expires_in': 'QR कोड @time में एक्सपायर होगा',
    'pay.last_check': 'आपका भुगतान जांचा जा रहा है…',
    'pay.open_app': 'UPI ऐप से भुगतान करें',
    'pay.no_app': 'कोई UPI ऐप नहीं खुला। दूसरे फ़ोन से QR कोड स्कैन करें।',
    'pay.paying_to': 'किसे भुगतान',
    'pay.order_id': 'ऑर्डर ID',
    'pay.copied': 'ऑर्डर ID कॉपी हो गया।',
    'pay.waiting': 'आपके भुगतान का इंतज़ार है',
    'pay.waiting_body': 'यह पेज अपने आप अपडेट होता है। इसे खुला रखें।',
    'pay.success': 'भुगतान मिल गया',
    'pay.success_body':
        '@amount का भुगतान हुआ। आपका @name प्लान शुरू हो रहा है…',
    'pay.leave_title': 'यह भुगतान छोड़ें?',
    'pay.leave_body':
        'अगर आपने भुगतान कर दिया है, तो इंतज़ार करें। भुगतान कन्फ़र्म होते ही '
        'आपका प्लान शुरू होगा।',
    'pay.cancel_txn': 'ट्रांज़ैक्शन रद्द करें',
    'pay.wait': 'इंतज़ार करें',
    'pay.time_left': 'बचा समय',
    'pay.cancelled': 'ट्रांज़ैक्शन रद्द हो गया।',
    'pay.footer':
        'UPI से भुगतान। भुगतान कन्फ़र्म होते ही आपका प्लान शुरू होगा।',
    'pay.amount': 'राशि',
    'pay.offer': '@price पर @percent% की छूट',
    'pay.scan': 'स्कैन करके भुगतान करें',
    'pay.sign_in': 'भुगतान का QR कोड पाने के लिए Google से साइन इन करें।',
    'pay.offline': 'पेमेंट सर्वर से संपर्क नहीं हुआ। अपना इंटरनेट जांचें।',
    'pay.failed': 'QR कोड लोड नहीं हुआ। कृपया फिर से कोशिश करें।',
    'pay.rejected':
        'पेमेंट सर्वर ने आपका साइन इन स्वीकार नहीं किया। साइन आउट करके फिर से '
        'साइन इन करें, फिर दोबारा कोशिश करें।',
    'pay.too_many':
        'आपके बहुत सारे QR कोड बिना भुगतान के हैं। 3 मिनट रुककर फिर से कोशिश '
        'करें।',
    'pay.expired': 'यह QR कोड एक्सपायर हो गया है। भुगतान के लिए नया लें।',
    'pay.retry': 'फिर से कोशिश करें',
    'plan.joined_title': 'आप अब @name टेस्टर हैं!',
    'plan.joined_body': '@date तक टास्क पर ज़्यादा इनाम मिलेगा।',
    'plan.limit_reached':
        'इस महीने की कमाई सीमा पूरी हो गई। बड़ा प्लान लें, या अगला महीना शुरू '
        'होने पर इनाम लें।',
    'plan.limit_partial':
        'आपकी मासिक सीमा में सिर्फ @left बचे हैं। अभी लेने पर @reward की जगह '
        '@left मिलेंगे।',
    'plan.see_plans': 'प्लान देखें',

    // Refer and earn
    'refer.title': 'रेफ़र करें और कमाएं',
    'refer.hero': 'दोस्तों को बुलाएं, हर एक पर @reward कमाएं',
    'refer.hero_body':
        'आपके दोस्त को भी @bonus मिलेंगे। जब वे अपना पहला लक्ष्य पूरा करेंगे, '
        'तब दोनों को पैसे मिलेंगे।',
    'refer.your_code': 'आपका इनवाइट कोड',
    'refer.copy': 'कॉपी',
    'refer.code_copied': 'इनवाइट कोड कॉपी हो गया।',
    'refer.whatsapp': 'WhatsApp',
    'refer.copy_link': 'लिंक कॉपी',
    'refer.link_copied': 'इनवाइट मैसेज और लिंक कॉपी हो गया।',
    'refer.message':
        'Testora Pro पर गेम खेलें और इनाम कमाएं! मेरे कोड @code से साइन अप करें '
        'और पहला लक्ष्य पूरा करने पर @bonus पाएं: @link',
    'refer.stat_joined': 'जुड़े दोस्त',
    'refer.stat_earned': 'कमाए',
    'refer.stat_month': 'इस महीने इनाम',
    'refer.month_value': '@count/@cap',
    'refer.how': 'यह कैसे काम करता है',
    'refer.step1': 'अपना लिंक या कोड दोस्तों को भेजें।',
    'refer.step2': 'वे वेबसाइट या Android ऐप पर साइन अप करके आपका कोड डालें।',
    'refer.step3':
        'उनका पहला लक्ष्य पूरा होने पर आपको @reward और उन्हें @bonus मिलेंगे।',
    'refer.have_code': 'क्या आपके पास इनवाइट कोड है?',
    'refer.code_hint': 'कोड या इनवाइट लिंक',
    'refer.paste': 'पेस्ट',
    'refer.apply': 'लगाएं',
    'refer.remove': 'कोड हटाएं',
    'refer.used_code': 'आप कोड @code से जुड़े',
    'refer.welcome_pending':
        'अपना @bonus वेलकम बोनस पाने के लिए कोई लक्ष्य लें।',
    'refer.welcome_paid': '@bonus का वेलकम बोनस मिल गया।',
    'refer.code_applied_title': 'इनवाइट कोड जुड़ गया',
    'refer.code_applied': 'अपना @bonus वेलकम बोनस पाने के लिए कोई लक्ष्य लें।',
    'refer.err_invalid': 'यह Testora Pro इनवाइट कोड नहीं है।',
    'refer.err_own': 'आप अपना ही कोड नहीं लगा सकते।',
    'refer.err_used': 'आप पहले ही एक इनवाइट कोड लगा चुके हैं।',
    'refer.err_late':
        'इनवाइट कोड साइन अप के पहले @days दिनों में ही लग सकता है।',
    'refer.friends': 'आपके दोस्त',
    'refer.no_friends': 'अभी कोई दोस्त नहीं। शुरू करने के लिए अपना लिंक भेजें।',
    'refer.status_waiting': 'पहले लक्ष्य का इंतज़ार',
    'refer.status_rewarded': '@amount कमाए',
    'refer.status_capped': 'मासिक सीमा पूरी',
    'refer.capped_body': 'महीने में सिर्फ @cap दोस्तों पर इनाम मिलता है। यह दोस्त उसके बाद जुड़ा।',
    'refer.joined_on': '@date को जुड़े',
    'refer.demo_add': 'डेमो दोस्त जोड़ें',
    'refer.demo_goal': 'लक्ष्य पूरा करें',
    'refer.friend_reward_title': 'दोस्त का बोनस!',
    'refer.friend_reward_caption': '@name ने अपना पहला लक्ष्य पूरा किया',
    'refer.card_title': 'दोस्तों को बुलाएं, हर एक पर @reward पाएं',
    'refer.card_body': 'आपके दोस्तों को भी @bonus मिलेंगे',
    'refer.terms':
        'सिर्फ एक स्तर: आप उन दोस्तों पर कमाते हैं जिन्हें आपने बुलाया, उनके '
        'दोस्तों पर नहीं। इनाम खेलने पर मिलता है, प्लान खरीदने पर कभी नहीं। '
        'महीने में @cap दोस्तों तक इनाम। नकली या डुप्लिकेट खातों का इनाम रद्द '
        'होगा।',
    'refer.demo_note':
        'डेमो: कोई भी सही बनावट वाला कोड चलता है, दोस्त नकली हैं।',
    'login.invited': 'कोड @code से बुलाया गया',
    'login.invited_body': 'पहला लक्ष्य पूरा करने पर आपको @bonus मिलेंगे।',
    'login.code_sheet_body':
        'दोस्त का भेजा लिंक या कोड पेस्ट करें। पहला लक्ष्य पूरा करने पर आपको '
        '@bonus मिलेंगे।',
    'login.get_app': 'Android ऐप पाएं',
    'login.get_app_body': 'Testora Pro ऐप से फ़ोन पर खेलें।',
    'login.get_app_code':
        'डाउनलोड करते ही आपका इनवाइट लिंक कॉपी हो जाएगा। ऐप की साइन-इन '
        'स्क्रीन पर उसे पेस्ट करें।',
    'login.download': 'डाउनलोड',
    'login.open_app': 'ऐप में खोलें',
    'login.code_copied':
        'इनवाइट लिंक कॉपी हो गया। ऐप में "क्या आपके पास इनवाइट कोड है?" पर '
        'टैप करके पेस्ट करें।',
    'tx.referral': 'रेफ़रल बोनस',
    'tx.referral_friend': '@name आपके कोड से जुड़े',
    'tx.referral_welcome': 'वेलकम बोनस · कोड @code',
    'reward.welcome_too': '+@bonus वेलकम बोनस भी · बैलेंस @balance',

    // Profile
    'profile.title': 'प्रोफ़ाइल',
    'profile.guest_mode': 'मेहमान मोड',
    'profile.account_id': 'अकाउंट ID: @id',
    'profile.id_copied': 'अकाउंट ID कॉपी हो गया।',
    'profile.total_earned': 'कुल कमाई',
    'profile.goals_completed': 'पूरे लक्ष्य',
    'profile.games_played': 'खेले गए गेम',
    'profile.streak': 'चेक-इन सिलसिला',
    'profile.days': '@count दिन',
    'profile.days_one': '1 दिन',
    'profile.language': 'भाषा',
    'profile.demo_tools': 'डेमो टूल्स',
    'profile.reset_title': 'डेमो प्रगति रीसेट करें',
    'profile.reset_body':
        'इससे आपका वॉलेट, प्लान, लक्ष्य और सिलसिला मिट जाएगा और सैंपल डेटा वापस आ '
        'जाएगा।',
    'profile.reset': 'रीसेट करें',
    'profile.reset_done': 'डेमो प्रगति रीसेट हो गई।',
    'profile.replay_intro': 'परिचय फिर से दिखाएं',
    'profile.sign_out': 'साइन आउट',
  };
}
