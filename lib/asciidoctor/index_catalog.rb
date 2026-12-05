# frozen_string_literal: true

begin
  require 'ffi-icu'
rescue LoadError # rubocop:disable Lint/SuppressedException
end unless defined? ICU

module Asciidoctor
  class IndexCatalog
    LeadingAlphaRx = /^\p{Alpha}/
    CategoryNameTransliterationIDs = 'Any-Latin;Latin-ASCII;Any-Upper'

    def initialize lang = nil
      @categories = {}
      @locale = lang || 'en'
      @sequence = 0
    end

    def next_anchor_name
      %(_indexterm_#{@sequence += 1})
    end

    def create_dest parent
      IndexDestination.new next_anchor_name, parent
    end

    def store_term names, dest, assoc = nil
      if !(::Array === names)
        store_primary_term names, dest, assoc
      elsif (num_terms = names.size) == 1
        store_primary_term names[0], dest, assoc
      elsif num_terms == 2
        store_secondary_term names[0], names[1], dest, assoc
      elsif num_terms > 2
        store_tertiary_term names[0], names[1], names[2], dest, assoc
      end
    end

    def store_primary_term name, dest = nil, assoc = nil
      (init_category name).store_term name, dest, assoc
    end

    def store_secondary_term primary_name, secondary_name, dest = nil, assoc = nil
      (store_primary_term primary_name).store_term secondary_name, dest, assoc
    end

    def store_tertiary_term primary_name, secondary_name, tertiary_name, dest, assoc = nil
      (store_secondary_term primary_name, secondary_name).store_term tertiary_name, dest, assoc
    end

    def init_category name
      if LeadingAlphaRx.match? (name = FormattedName.extract_text name)
        chr = name.chr
        chr = !(defined? ::ICU::Transliteration) || chr.ascii_only? ?
          chr.upcase :
          ((::ICU::Transliteration::Transliterator.new CategoryNameTransliterationIDs).transliterate chr)
      else
        chr = '@'
      end
      @categories[chr] ||= (IndexTermCategory.new chr, @locale)
    end

    def find_category name
      @categories[name]
    end

    def find_primary_term name
      @categories.each_value do |category|
        if (term = category.terms.find {|candidate| candidate.name.text == name })
          return term
        end
      end
      nil
    end

    def link_associations parent = nil
      if parent
        parent.terms.each do |term|
          if (see_name = (associations = term.associations)[:see])
            term.see = (find_primary_term see_name) || (UnresolvedIndexTerm.new see_name, @locale)
          elsif (see_also_names = associations[:see_also])
            term.see_also = see_also_names.map do |see_also_name|
              (find_primary_term see_also_name) || (UnresolvedIndexTerm.new see_also_name, @locale)
            end.sort
          end
          link_associations term if term.parent?
        end
      else
        @categories.each_value {|category| link_associations category }
      end
      nil
    end

    def empty?
      @categories.empty?
    end

    def categories
      @categories.empty? ? [] : @categories.values.sort
    end
  end

  class IndexDestination
    attr_reader :id

    def initialize id, parent
      @id = id
      @parent = parent
    end

    def section
      @section ||= begin
        node = @parent
        until Section === node
          if (next_ancestor = node.parent)
            node = next_ancestor
          else
            break if !node.nested? || (node.header? && !node.notitle)
            node = node.parent_cell.column.table
          end
        end
        node
      end
    end
  end

  class IndexTermGroup
    include Comparable

    attr_reader :name

    def initialize name, locale = nil
      @name = FormattedName.new name
      @locale = locale || 'en'
      @terms = {}
    end

    def store_term name, dest = nil, assoc = nil
      term = (@terms[FormattedName.extract_text name] ||= IndexTerm.new name, @locale)
      term.add_dest dest
      unless assoc.nil_or_empty?
        if (see = assoc[:see])
          term.associations[:see] ||= see
        elsif (see_also = assoc[:see_also])
          (term.associations[:see_also] ||= ::Set.new).merge see_also
        end
      end
      term
    end

    def terms
      @terms.empty? ? [] : @terms.values.sort
    end

    def <=> other
      comparable_name = @name.text
      other_comparable_name = other.name.text
      if (IndexTermCategory === self) || (verdict = comparable_name.casecmp other_comparable_name) == 0
        comparable_name <=> other_comparable_name
      elsif (defined? ::ICU::Collation) && !(comparable_name.ascii_only? && other_comparable_name.ascii_only?)
        (::ICU::Collation::Collator.new @locale).compare comparable_name, other_comparable_name
      else
        verdict
      end
    end
  end

  class IndexTermCategory < IndexTermGroup; end

  class UnresolvedIndexTerm < IndexTermGroup; end

  class IndexTerm < IndexTermGroup
    attr_reader :associations

    attr_reader :dests

    attr_reader :see

    attr_accessor :see_also

    def initialize name, locale = nil
      super
      @dests = ::Set.new
      @associations = {}
      @see = @see_also = nil
    end

    def add_dest dest
      @dests << dest if dest
      self
    end

    def dests_by_section
      @dests.group_by {|dest| dest.section }
    end

    def facet?
      @dests.empty? && !@see
    end

    def parent?
      !@terms.empty?
    end

    def see= see
      @dests.clear
      @see = see
    end
  end

  class FormattedName < String
    def text
      @text ||= (self.class.extract_text self)
    end

    class << self
      def extract_text name
        (name.include? '<') ? (name.gsub XmlSanitizeRx, '') : name
      end
    end
  end
end
