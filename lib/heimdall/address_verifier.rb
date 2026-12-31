module Heimdall
  class AddressVerifier

    PO_BOX = /\A\s*(?:p\.?\s*o\.?\s*|post\s+office\s+)box(?:\b|(?=\d))/i

    ERROR_MAPPINGS = {
      deliverable_incorrect_unit: DeliverableIncorrectUnitError,
      deliverable_missing_unit: DeliverableMissingUnitError,
      deliverable_unnecessary_unit: DeliverableUnnecessaryUnitError,
      undeliverable: UndeliverableAddressError,
    }.freeze

    delegate :line1, :line2, :city, :state, :zip_code, to: :address

    def initialize(address)
      @address = address
    end

    def call
      verify_address
    rescue UndeliverableAddressError, UnverifiableAddressError => e
      add_error(e)
      log_error(e)
    end

    protected

    attr_reader :last_response, :address

    def address_standardizer
      address.standardizer
    end

    def po_box_field
      return :street1 if PO_BOX =~ line1
      return :street2 if PO_BOX =~ line2
    end

    def verify_address
      field = po_box_field
      if field
        address.verified = false
        address.errors.add(
          field,
          "We cannot deliver to a PO box. Please enter a street address."
        )
      elsif has_error?
        fail error_class
      else
        address.verified = true
      end
    end

    def has_error?
      ERROR_MAPPINGS[deliverability_status].present?
    end

    def error_class
      ERROR_MAPPINGS[deliverability_status]
    end

    def deliverability_status
      address_standardizer.deliverability.to_sym
    end

    def add_error(error)
      address.errors.add(error.attribute, message: error.message)
    end

    def log_error(e)
      Heimdall.log.error "Error occurred while verifying #{address}, " \
                         "message: #{e.message}"
    end

  end
end
