# frozen_string_literal: true

require "rails_helper"

RSpec.describe QuickEntry::Parser do
  let(:user) { create(:user) }
  let(:space) { user.spaces.first }

  def parse(text, locale: :en) = described_class.parse(text, space: space, locale: locale)

  describe "amount" do
    it "reads plain digits and thousands separators" do
      expect(parse("2000 zem").amount).to eq(2000)
      expect(parse("2 000 zem").amount).to eq(2000)
    end

    it "reads k/m shorthands" do
      expect(parse("5k groceries").amount).to eq(5000)
      expect(parse("2.5k groceries").amount).to eq(2500)
    end

    it "prefers the number carrying the currency when several appear, and keeps the date apart" do
      draft = parse("Attieke 25 boules DD Trade Republic à 10€ le 15 août", locale: :fr)
      expect(draft.amount).to eq(10)
      expect(draft.amount_candidates).to eq([ 25, 10 ])
      expect(draft.unresolved).not_to include(:amount)
      expect(draft.transaction_date).to eq(Date.new(Date.current.year, 8, 15))
      expect(parse("$20 lunch and 5 tip").amount).to eq(20)
    end

    it "flags several bare numbers as ambiguous, best guess first" do
      draft = parse("25 boules attieke 10 chacune", locale: :fr)
      expect(draft.amount).to eq(25)
      expect(draft.amount_candidates).to eq([ 25, 10 ])
      expect(draft.unresolved).to include(:amount)
      expect(draft).not_to be_confident
    end

    it "does not count a fee as a competing amount" do
      create(:account, space: space, name: "Ecobank")
      create(:account, space: space, name: "Mobile money")
      draft = parse("transferred 50000 from Ecobank to Mobile money with 500 fee")
      expect(draft.amount).to eq(50_000)
      expect(draft.unresolved).not_to include(:amount)
    end

    it "reads spelled-out numbers (EN and FR)" do
      expect(parse("two thousand").amount).to eq(2000)
      expect(parse("deux mille cinq cents", locale: :fr).amount).to eq(2500)
    end

    it "reads spelled-out numbers in the other language when nothing else tells the language" do
      expect(parse("five thousand lunch", locale: :fr).amount).to eq(5000)
      expect(parse("cinq mille dejeuner", locale: :en).amount).to eq(5000)
    end
  end

  describe "category + kind" do
    it "infers an expense category from a merchant/mode" do
      draft = parse("2000 zem")
      expect(draft.kind).to eq("expense")
      expect(draft.transaction_type_name).to eq(TransactionTaxonomy.name("moto_taxi", :en))
      expect(draft).to be_confident
    end

    it "infers income from an income word + category (FR)" do
      draft = parse("reçu 50000 salaire", locale: :fr)
      expect(draft.kind).to eq("income")
      expect(draft.amount).to eq(50_000)
      expect(draft.transaction_type_name).to eq(TransactionTaxonomy.name("salary", :fr))
      expect(draft).to be_confident
    end

    it "lets the category settle the kind when no kind word fired" do
      # "rent" is an expense category; no kind keyword, so it stays expense
      expect(parse("25000 rent").kind).to eq("expense")
    end

    it "reads an unknown verb as expense until a learned keyword is approved" do
      expect(parse("j'ai dépanné Ali de 2000", locale: :fr).kind).to eq("expense")

      LearnedKeyword.teach(phrase: "dépanné", kind: "debt_out", source: "ai").approve!

      expect(parse("j'ai dépanné Ali de 2000", locale: :fr).kind).to eq("debt_out")
    end

    it "consults a learned keyword only as a gap-fill, never over a built-in" do
      LearnedKeyword.teach(phrase: "depanne", kind: "debt_out", source: "ai")&.approve!
      # a built-in income word still wins outright
      expect(parse("reçu 50000 salaire", locale: :fr).kind).to eq("income")
    end
  end

  describe "date" do
    it "defaults to today and reads yesterday/hier" do
      expect(parse("2000 zem").transaction_date).to eq(Date.current)
      expect(parse("5k groceries yesterday").transaction_date).to eq(Date.current - 1)
      expect(parse("2000 zem hier", locale: :fr).transaction_date).to eq(Date.current - 1)
    end

    it "reads day-before-yesterday and N days/weeks ago" do
      expect(parse("2000 zem day before yesterday").transaction_date).to eq(Date.current - 2)
      expect(parse("2000 zem avant-hier", locale: :fr).transaction_date).to eq(Date.current - 2)
      expect(parse("5k groceries 3 days ago").transaction_date).to eq(Date.current - 3)
      expect(parse("5k groceries 2 weeks ago").transaction_date).to eq(Date.current - 14)
    end

    it "reads a named weekday as its most recent past occurrence" do
      monday = Date.current - ((Date.current.cwday - 1) % 7)
      expect(parse("2000 zem on monday").transaction_date).to eq(monday)
    end

    it "reads absolute named-month dates (FR and EN)" do
      expect(parse("courses 2000 le 16 juin 2026", locale: :fr).transaction_date).to eq(Date.new(2026, 6, 16))
      expect(parse("courses 2000 le 16 juin", locale: :fr).transaction_date).to eq(Date.new(Date.current.year, 6, 16))
      expect(parse("groceries 2000 on june 16 2026").transaction_date).to eq(Date.new(2026, 6, 16))
      expect(parse("groceries 2000 on june 16").transaction_date).to eq(Date.new(Date.current.year, 6, 16))
    end

    it "reads a month name in the other language when nothing else tells the language" do
      expect(parse("lunch 4000 on 12 march", locale: :fr).transaction_date).to eq(Date.new(Date.current.year, 3, 12))
      expect(parse("dejeuner 4000 le 12 mars", locale: :en).transaction_date).to eq(Date.new(Date.current.year, 3, 12))
      expect(parse("dejeuner 4000 le 12 mars", locale: :en).amount).to eq(4000)
    end

    it "reads numeric dates, day-first in FR and month-first in EN" do
      expect(parse("taxi 1500 le 16/06", locale: :fr).transaction_date).to eq(Date.new(Date.current.year, 6, 16))
      expect(parse("taxi 1500 le 16/06/2026", locale: :fr).transaction_date).to eq(Date.new(2026, 6, 16))
      expect(parse("taxi 1500 on 06/16").transaction_date).to eq(Date.new(Date.current.year, 6, 16))
      # impossible month-first reading falls back to day-first
      expect(parse("taxi 1500 on 16/06").transaction_date).to eq(Date.new(Date.current.year, 6, 16))
    end

    it "never reads date digits as the amount" do
      draft = parse("courses 2000 le 16 juin 2026", locale: :fr)
      expect(draft.amount).to eq(2000)

      expect(parse("16/06 taxi 1500", locale: :fr).amount).to eq(1500)
      expect(parse("approvisionnement 2300 le 16 juin 2026", locale: :fr).amount).to eq(2300)
    end

    it "keeps a decimal amount written right after a named date" do
      draft = parse("Carrefour 27 septembre 13.76€", locale: :fr)
      expect(draft.amount).to eq(13.76)
      expect(draft.transaction_date).to eq(Date.new(Date.current.year, 9, 27))
      expect(parse("Carrefour 27 septembre 13,76 €", locale: :fr).amount).to eq(13.76)
      expect(parse("Carrefour 27 septembre 1500", locale: :fr).amount).to eq(1500)
      expect(parse("groceries june 16 12.50").amount).to eq(12.5)
      expect(parse("5k groceries 3 days ago").amount).to eq(5000)
    end
  end

  describe "custom transaction types" do
    it "resolves a spoken word to the user's own category ('Contribution DD')" do
      create(:transaction_type, space: space, name: "Contribution DD", kind: :expense)

      draft = parse("contribution 1430 de mon Wise", locale: :fr)
      expect(draft.transaction_type_name).to eq("Contribution DD")
      expect(draft.kind).to eq("expense")
    end

    it "lets a custom income type settle the kind when no kind word fired" do
      create(:transaction_type, space: space, name: "Gombo business", kind: :income)

      draft = parse("gombo 15000", locale: :fr)
      expect(draft.transaction_type_name).to eq("Gombo business")
      expect(draft.kind).to eq("income")
    end

    it "does not let a custom type override an explicit kind keyword" do
      create(:transaction_type, space: space, name: "Contribution DD", kind: :expense)

      draft = parse("reçu 5000 contribution", locale: :fr)
      expect(draft.kind).to eq("income")
      expect(draft.transaction_type_name).not_to eq("Contribution DD")
    end
  end

  describe "account" do
    it "matches an existing account name" do
      create(:account, space: space, name: "MTN MoMo")
      expect(parse("2000 zem from MTN MoMo").account_name).to eq("MTN MoMo")
    end

    it "is blank when no account is mentioned" do
      expect(parse("2000 zem").account_name).to be_nil
    end

    it "maps a brand only to an account named after it, never to a sibling operator" do
      create(:account, space: space, name: "Moov Money")
      expect(parse("3500 groceries yesterday MTN").account_name).to be_nil

      create(:account, space: space, name: "MTN MoMo")
      expect(parse("3500 groceries yesterday MTN").account_name).to eq("MTN MoMo")
    end

    it "maps a generic instrument word to any account of its group" do
      create(:account, space: space, name: "Moov Money")
      expect(parse("3500 groceries by momo").account_name).to eq("Moov Money")
      expect(parse("3500 provisions en espèces", locale: :fr).account_name).to be_nil
    end

    it "matches a single word of an account's name" do
      create(:account, space: space, name: "Tontine Maman")
      expect(parse("5000 riz tontine").account_name).to eq("Tontine Maman")
    end

    it "never turns a misspelling into an approximate account" do
      create(:account, space: space, name: "NSIA Banque")
      expect(parse("2000 zem nsai").account_name).to be_nil
    end

    it "stays blank when the word is shared by several accounts" do
      create(:account, space: space, name: "Tontine Maman")
      create(:account, space: space, name: "Tontine Quartier")
      expect(parse("5000 riz tontine").account_name).to be_nil
    end

    it "ignores archived accounts" do
      create(:account, space: space, name: "Tontine Maman", archived_at: Time.current)
      expect(parse("5000 riz tontine").account_name).to be_nil
      expect(parse("5000 riz Tontine Maman").account_name).to be_nil
    end
  end

  describe "transfer" do
    it "extracts both ends + a spelled-out fee and is confident when both accounts exist (FR)" do
      create(:account, space: space, name: "Orabank")
      create(:account, space: space, name: "Mobile money")

      draft = parse(
        "J'ai transféré 300k de mon Orabank à mon Mobile money et ça m'a pris sept cent comme frais",
        locale: :fr
      )

      expect(draft.kind).to eq("transfer")
      expect(draft.amount).to eq(300_000)
      expect(draft.from_account_name).to eq("Orabank")
      expect(draft.to_account_name).to eq("Mobile money")
      expect(draft.fee_amount).to eq(700)
      expect(draft).to be_confident
    end

    it "prefills what it can but stays unconfident when an account is unknown (EN)" do
      create(:account, space: space, name: "Mobile money")

      draft = parse("transferred 50000 from Ecobank to Mobile money with 500 fee")

      expect(draft.amount).to eq(50_000)
      expect(draft.from_account_name).to be_nil
      expect(draft.to_account_name).to eq("Mobile money")
      expect(draft.fee_amount).to eq(500)
      expect(draft).not_to be_confident
      expect(draft.unresolved).to include(:from_account)
    end

    it "does not mistake the main amount for a fee" do
      create(:account, space: space, name: "Cash")
      create(:account, space: space, name: "Wave")

      draft = parse("transfer 10000 from Cash to Wave")
      expect(draft.fee_amount).to be_nil
    end
  end

  describe "confidence / fallback" do
    it "is not confident without an amount" do
      draft = parse("groceries")
      expect(draft.amount).to be_nil
      expect(draft).not_to be_confident
      expect(draft.unresolved).to include(:amount)
    end

    it "is not confident without a category" do
      draft = parse("5k")
      expect(draft).not_to be_confident
      expect(draft.unresolved).to include(:category)
    end

    it "routes a transfer with unknown accounts to the manual form (not auto-create)" do
      expect(parse("transfer 10000 to savings")).not_to be_confident
    end
  end

  describe "debts" do
    it "extracts the counterparty and auto-creates a new lent debt" do
      draft = parse("lent 5000 to John")
      expect(draft.kind).to eq("debt_out")
      expect(draft.amount).to eq(5000)
      expect(draft.contact_name).to eq("John")
      expect(draft.direction).to eq("lent")
      expect(draft).to be_confident
    end

    it "extracts the counterparty for a borrowed debt (FR)" do
      draft = parse("emprunté 10000 à Marie", locale: :fr)
      expect(draft.kind).to eq("debt_in")
      expect(draft.contact_name).to eq("Marie")
      expect(draft.direction).to eq("borrowed")
      expect(draft).to be_confident
    end

    it "does not swallow trailing words into the name" do
      expect(parse("lent 5000 to John for rent").contact_name).to eq("John")
    end

    it "recognises the noun 'prêt' and captures the source account (FR)" do
      create(:account, space: space, name: "Mobile Money")
      draft = parse("35000 de prêt à Angélique de mon Mobile Money", locale: :fr)
      expect(draft.kind).to eq("debt_out")
      expect(draft.amount).to eq(35_000)
      expect(draft.contact_name).to eq("Angélique")
      expect(draft.account_name).to eq("Mobile Money")
      expect(draft).to be_confident
    end

    it "prefills the form when no counterparty can be read" do
      draft = parse("lent 5000")
      expect(draft.contact_name).to be_nil
      expect(draft.unresolved).to include(:debt)
      expect(draft).not_to be_confident
    end

    # kind + direction drive the form's four cards: (debt_out, lent) "J'ai prêté à X",
    # (debt_in, borrowed) "X m'a prêté", (debt_in, lent) "X m'a remboursé", (debt_out, borrowed)
    # "J'ai remboursé X".
    describe "who lends to whom" do
      def flow(text, locale: :fr)
        d = parse(text, locale: locale)
        [ d.kind, d.direction, d.contact_name ]
      end

      it "reads 'X m'a prêté' as a loan I received (money in, I owe more)" do
        draft = parse("Doris m'a prêté 12,95 euros", locale: :fr)
        expect(draft.kind).to eq("debt_in")
        expect(draft.direction).to eq("borrowed")
        expect(draft.contact_name).to eq("Doris")
        expect(draft.amount).to eq(12.95)
        expect(draft).to be_confident
      end

      it "keeps 'j'ai prêté à X' as a loan I made" do
        expect(flow("j'ai prêté 12,95 euros à Doris")).to eq([ "debt_out", "lent", "Doris" ])
        expect(flow("prêté 5000 à Doris")).to eq([ "debt_out", "lent", "Doris" ])
      end

      it "reads 'X m'a remboursé' as them paying back what I lent" do
        expect(flow("Doris m'a remboursé 20 euros")).to eq([ "debt_in", "lent", "Doris" ])
        expect(flow("Doris m'a remboursé 20,50 €")).to eq([ "debt_in", "lent", "Doris" ])
      end

      it "reads 'j'ai remboursé X' as me paying back what I borrowed" do
        expect(flow("j'ai remboursé Doris 20 euros")).to eq([ "debt_out", "borrowed", "Doris" ])
        expect(flow("j'ai remboursé 20 euros à Doris")).to eq([ "debt_out", "borrowed", "Doris" ])
        expect(flow("remboursé 20 euros à Doris")).to eq([ "debt_out", "borrowed", "Doris" ])
      end

      it "flips 'emprunté' and 'doit' the same way" do
        expect(flow("j'ai emprunté 10000 à Marie")).to eq([ "debt_in", "borrowed", "Marie" ])
        expect(flow("Marie m'a emprunté 10000")).to eq([ "debt_out", "lent", "Marie" ])
        expect(flow("Marie me doit 10000")).to eq([ "debt_out", "lent", "Marie" ])
      end

      it "handles the English forms" do
        expect(flow("Doris lent me 50", locale: :en)).to eq([ "debt_in", "borrowed", "Doris" ])
        expect(flow("lent 50 to Doris", locale: :en)).to eq([ "debt_out", "lent", "Doris" ])
        expect(flow("borrowed 50 from Doris", locale: :en)).to eq([ "debt_in", "borrowed", "Doris" ])
        expect(flow("Doris owes me 50", locale: :en)).to eq([ "debt_out", "lent", "Doris" ])
        expect(flow("I owe Doris 50", locale: :en)).to eq([ "debt_in", "borrowed", "Doris" ])
        expect(flow("Doris paid me back 50", locale: :en)).to eq([ "debt_in", "lent", "Doris" ])
        expect(flow("I paid Doris back 50", locale: :en)).to eq([ "debt_out", "borrowed", "Doris" ])
        expect(flow("paid back 50 to Doris", locale: :en)).to eq([ "debt_out", "borrowed", "Doris" ])
      end

      it "keeps a possessive with the subject and a two-word name" do
        expect(flow("ma soeur m'a prêté 50")).to eq([ "debt_in", "borrowed", "ma soeur" ])
        expect(flow("Jean Paul m'a prêté 50")).to eq([ "debt_in", "borrowed", "Jean Paul" ])
      end

      it "reads the flow but no person from a pronoun subject" do
        draft = parse("elle m'a prêté 50", locale: :fr)
        expect([ draft.kind, draft.direction ]).to eq([ "debt_in", "borrowed" ])
        expect(draft.contact_name).to be_nil
        expect(draft.unresolved).to include(:debt)
      end

      it "leaves a refund with nobody on the other side as income" do
        draft = parse("remboursement Amazon 20 euros", locale: :fr)
        expect(draft.kind).to eq("income")
        expect(parse("refund 20 from the store").kind).to eq("income")
      end
    end
  end
end
