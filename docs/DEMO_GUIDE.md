# EazyAccounting — How I Built It, and How to Demo It

## The idea

Most small shop owners aren't accountants. They know what they sold today and what they paid for,
but words like "debit", "credit" or "trial balance" don't mean much to them.

So my idea was an app where the owner only has to say things like *"I sold 3 burgers"* or
*"I paid the electricity bill"*, and the app quietly does the proper accounting in the background.
An accountant (or a lecturer!) can still open the books and see that everything is done correctly.

I used a burger shop as the example business and called the shop side of the app **BurgerBoss**.

---

## Part 1 — The building journey

I built the app step by step with an AI coding assistant (Claude). For each step I explained what
I wanted, checked what came back, tested it, and asked for changes when something didn't work.
These are the main steps, including the problems I ran into along the way.

### Step 1: Getting the project to run at all

**What I asked for:** a clean starting point. A Flutter app connected to an online database
(Supabase), with a tidy folder structure so every screen is built the same way, and support for
English and Bahasa Melayu.

**What went wrong:** the Flutter version on my computer was too old. The online database package
wouldn't load, and each time the translations were generated, the translation files ended up empty.

**How I fixed it:** I asked for the project to be locked to a newer Flutter version, and for the
Android build tools to be upgraded to match.

**Then another problem:** the app worked when I ran it from my computer, but the installed
version on a phone couldn't connect to the internet at all. The "allow internet" permission had
only been set for testing mode, not for the real app. I asked for it to be added, and it worked.

### Step 2: Building the accounting core

**What I asked for:** the basics a textbook accounting system needs. A list of accounts, a
journal where every entry must balance, a ledger for each account, and a trial balance.

**What I checked:** I entered some practice transactions and made sure the trial balance always
agreed. If the debits and credits don't match, the app won't save the entry.

### Step 3: Realising the app was too hard for a shop owner

When I used the app myself, I noticed that only someone who already knows accounting could use
it. You had to choose which account to debit and which to credit for every single thing.

**What I did:** I wrote a plan (it's saved in the project as `burgerboss_plan.md`) to change the
app around. The new front screens would be:

- **Sell**: a simple till screen for selling burgers
- **Spend**: recording bills and expenses
- **Stock**: ingredients like buns, patties and cheese
- **Home**: today's sales and money at a glance

The accounting screens moved behind a **Books** button for whoever wants them.

**Decisions I had to make along the way** (the assistant asked, and I decided):

- The shop is owned by one person, so the owner has "Capital" and "Drawings".
- Old test data would be wiped and the shops set up again from scratch.
- Stock is tracked continuously: every burger sold takes its bun, patty and cheese out of stock.

**Then I built it in stages:** shop setup, then expenses, then selling, then stock, then staff
roles. After each stage I tested before moving on.

**Problem along the way:** when I added the "Export to PDF" button for reports, the app suddenly
wouldn't build. Two of the libraries it uses needed different versions of a third library. I
asked what was going on, and we fixed the version so they all work together.

### Step 4: Making it look consistent

**What went wrong:** each screen had been built at a different time, so buttons, pop-up messages
and option chips all looked slightly different.

**What I asked for:** one shared style for buttons, choices and pop-up dialogs, used everywhere.

**A bug found while testing this:** at the till, if I hid a product from the menu while it was
already in a customer's basket, it stayed in the basket at the old price. I asked for the basket
to refresh itself when the menu changes.

### Step 5: Building a Windows version

**What I asked for:** a way to build the app for Windows without setting everything up on my own
computer. Now GitHub builds it for me with one click, and I download the result.

### Step 6: Pausing the Stock feature

Stock works, but it needs a lot of setting up (every ingredient and recipe) before it's useful.
To keep the app simple for now, I asked for the Stock section to be hidden behind a single
on/off switch, so I can bring it back later without losing anything.

### Step 7 (last): Admin approval

**The problem:** anyone could sign up and start using the app. For a real business I wanted
someone in charge to decide who gets in.

**What I asked for:**

- New users can sign up, but they see **"Waiting for approval"** until an admin lets them in.
- The admin has a simple menu: **Approve users** (with a count of people waiting) or
  **Enter dashboard** to use the shop normally.
- On a **Users** screen the admin can approve, disable (with a reason the user can see) or
  re-enable people, and make someone else an admin.
- An admin can't lock themselves out, so there's always at least one admin.

I also asked for this to be protected in the database itself, not just by hiding buttons, so a
blocked user really can't get at any shop data.

**A bug I found after testing it:** I logged in as a **manager** and recorded an expense with a
photo of the receipt. The screen let me do it, but saving failed. The rule for uploading receipt
photos had been written before managers existed, so it only allowed owners and accountants.
I asked for it to follow the same rule as recording expenses, then tested it again with every
type of user: owner, accountant and manager can upload, and everyone else can't.

---

## Part 2 — The live demo (about 10–15 minutes)

### Get ready first

- Have three logins ready: an **admin**, an **owner** (with no shop yet), and a **cashier** who has
  signed up but **not** been approved yet.
- Do the year-end closing last, because it locks the year.

### The story you'll show

"A new burger shop opens. The owner sets it up, sells some burgers, pays some bills, and at the
end we check that the books are correct. Then we look at how the admin controls who can use the
app."

| # | What you do | What to say |
|---|---|---|
| 1 | Log in as the **owner** and create the shop "Burger Demo" | "The app asks simple questions to set the shop up." |
| 2 | Customers pay by **Cash** and **DuitNow QR**. Cash in drawer **RM 500**, bank **RM 5,000**. Kitchen equipment worth **RM 3,000**. Owes nobody. | "From this, the app works out that the owner has put in RM 8,500." |
| 3 | Home → **Put money in**: RM 1,000 into the bank | "The owner adds more of their own money." |
| 4 | **Sell**: 3 Beef Burgers + 2 Cheese Burgers (RM 32). Give a RM 2 discount. Customer pays RM 20 cash + RM 10 by QR. | "The cashier just taps burgers. Open the **Accounting entry** panel and you can see the proper debit and credit it made." |
| 5 | **Spend**: Electricity RM 120, paid from bank | "Paid today, so the money leaves the bank." |
| 6 | **Spend**: Rent RM 800, **not paid yet** | "It's still an expense this month, and the app remembers the shop owes it." |
| 7 | Home → **Take money out**: RM 50 cash for personal use | "This isn't a shop expense. It's the owner taking money out." |
| 8 | More → Books → **General Journal** | "Everything we just did, written as proper accounting entries automatically." |
| 9 | More → Reports → **Trial Balance** | "Both sides are RM 10,332, so the books balance." |
| 10 | More → Reports → **Profit or Loss**, then **Financial Position** → **Export PDF** | "A loss of RM 890 so far, because a full month's rent against one day of sales is normal for a new shop. What the shop owns equals what it owes plus the owner's share." |
| 11 | Profile → **Language → Bahasa Melayu** | "The whole app also works in Malay." |
| 12 | More → Reports → **Year-End Closing** | "The year is closed and the owner's capital is now RM 8,560." |

**Last: the admin feature**

| # | What you do | What to say |
|---|---|---|
| 13 | Log in as the **new cashier** | "They signed up, but they're stuck on *Waiting for approval*." |
| 14 | Log in as **admin** → **Approve users** (shows "1 waiting") → Approve | "Only the admin decides who gets in." |
| 15 | As the owner: More → **People** → **Invite someone** → Cashier → show the code. The cashier joins with the code. | "The cashier only sees the Sell screen. They can't see the books or the money." |
| 16 | As admin → Users → **Disable** the cashier with reason "Left the job" | "Now they see *Account disabled* and the reason." |
| 17 | As the owner: More → **Audit log** | "Every important change is recorded: who did it and when." |

### Numbers to check against the app

| | RM |
|---|---:|
| Cash in drawer | 470.00 |
| Bank | 5,890.00 |
| Kitchen equipment | 3,000.00 |
| Rent still owed | 800.00 |
| Sales after discount | 30.00 |
| Expenses (electricity + rent) | 920.00 |
| **Loss** | **890.00** |
| Trial balance, both sides | 10,332.00 |
| Owner's capital after year-end | 8,560.00 |

---

## Part 3 — Simple answers to likely questions

**Does the shop owner need to know accounting?**
No. They only sell, spend and put money in or take it out. The app writes the accounting entries.

**How do you know the accounting is right?**
Every entry must balance before it's saved, and the trial balance shows straight away if anything
is off. The reports are always calculated fresh from the journal, so they can't disagree with it.

**Can a cashier see the shop's profit?**
No. Each person gets a role (owner, manager, accountant, cashier, stock staff or viewer), and they
only see what their role allows.

**What if someone makes a mistake on a sale?**
They cancel it with a reason. The app records the opposite entry instead of deleting anything,
so there's always a trail.

**How did you test it?**
I tested each feature by hand as I went, and the project also has 187 automatic tests that check
the calculations and screens, plus database checks for who is allowed to do what.

**What would you add next?**
Bring back the Stock feature, add suppliers and purchase orders, and add staff payroll.
