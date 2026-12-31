require "spec_helper"

RSpec.describe Heimdall::AddressVerifier do

  describe "#call" do
    context "when given a post office box" do
      [
        "PO Box 123",
        " P.O. BOX 9",
        "p o box 123",
        "Post Office Box 42",
        "POBOX55",
      ].each do |line|
        it "rejects #{line} before requesting verification" do
          address = build(:fake_address, street1: line, verified: true)
          expect(address).not_to receive(:standardizer)

          described_class.new(address).call

          expect(address).not_to be_verified
          expect(address.errors[:street1]).to include(/PO box/i)
        end
      end

      it "reports a box on the second address line" do
        address = build(:fake_address, street2: "P.O. Box 12", verified: false)
        described_class.new(address).call

        expect(address.errors[:street2]).to include(/PO box/i)
        expect(address).not_to be_verified
      end

      it "allows a street name containing Box" do
        address = build(
          :fake_address, street1: "42 Boxwood Road", verified: false
        )
        stub_standardizer(address, "deliverable")
        described_class.new(address).call

        expect(address).to be_verified
      end
    end

    it "marks the address as verified" do
      address = build(:fake_address, verified: false)
      stub_standardizer(address, "deliverbale")
      verification_service = Heimdall::AddressVerifier.new(address)

      verification_service.call

      expect(address).to be_verified
    end

    context "when the address secondary unit is incorrect" do
      it "raises a DeliverableIncorrectUnitError" do
        address = build(:fake_address)
        stub_standardizer(address, "deliverable_incorrect_unit")
        verification_service = Heimdall::AddressVerifier.new(address)

        expect {
          verification_service.call
        }.to raise_error(Heimdall::DeliverableIncorrectUnitError)
      end
    end

    context "when the address secondary unit is missing" do
      it "raises a DeliverableMissingUnitError" do
        address = build(:fake_address)
        stub_standardizer(address, "deliverable_missing_unit")
        verification_service = Heimdall::AddressVerifier.new(address)

        expect {
          verification_service.call
        }.to raise_error(Heimdall::DeliverableMissingUnitError)
      end
    end

    context "when the address secondary unit is unnecessary" do
      it "raises a DeliverableUnnecessaryUnitError" do
        address = build(:fake_address)
        stub_standardizer(address, "deliverable_unnecessary_unit")
        verification_service = Heimdall::AddressVerifier.new(address)

        expect {
          verification_service.call
        }.to raise_error(Heimdall::DeliverableUnnecessaryUnitError)
      end
    end

    context "when the address is not found" do
      it "populates the street1 attribute in the errors hash" do
        address = build(:fake_address)
        stub_standardizer(address, "undeliverable")
        verification_service = Heimdall::AddressVerifier.new(address)

        verification_service.call

        expect(address.errors.messages[:street1]).
          to include(/The address cannot be found./)
      end
    end

    def stub_standardizer(address, deliverability)
      standardizer = Heimdall::AddressStandardizer.new(address)
      allow(standardizer).to receive(:deliverability).and_return(deliverability)
      allow(Heimdall::AddressStandardizer).to receive(:new).
        and_return(standardizer)
      standardizer
    end

  end
end
