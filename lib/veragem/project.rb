# frozen_string_literal: true

require "json"

module Veragem
  # The gem to generate: the values given, checked, and what follows from them.
  class Project
    # GitHub's rule for a user or organization name: ASCII's letters, which /i would widen to Unicode's
    # (ſ, the Kelvin sign).
    GITHUB = /\A[a-zA-Z\d](?:[a-zA-Z\d]|-(?=[a-zA-Z\d])){0,38}\z/
    # Each value a refusal names otherwise than its key.
    FIELDS = { github: "GitHub user", license: "license (#{License::CHOICES})", orcid: "ORCID iD" }.freeze
    # The values that may be none, and how an option gives none: a question takes "-".
    OPTIONAL = { email: "--no-email", given_names: "--no-given-names", alias: "--no-alias",
                 orcid: "leave --orcid out", keywords: "leave --keywords out" }.freeze
    private_constant :GITHUB, :FIELDS

    # The gem's name.
    # @return [String]
    attr_reader :name
    # Its author.
    # @return [String]
    attr_reader :author
    # The author's email, none nil.
    # @return [String, nil]
    attr_reader :email
    # The GitHub user or organization.
    # @return [String]
    attr_reader :github
    # Its summary.
    # @return [String]
    attr_reader :summary
    # Its licence's choice: mit, apache or dual.
    # @return [String]
    attr_reader :license
    # CITATION.cff's given names, none nil.
    # @return [String, nil]
    attr_reader :given_names
    # CITATION.cff's family names, nil without a citation.
    # @return [String, nil]
    attr_reader :family_names
    # CITATION.cff's alias, none nil.
    # @return [String, nil]
    attr_reader :alias_name
    # CITATION.cff's ORCID iD, its URL; none nil.
    # @return [String, nil]
    attr_reader :orcid
    # CITATION.cff's keywords, none nil.
    # @return [Array<String>, nil]
    attr_reader :keywords

    # The value +key+ names, as a refusal names it: `GitHub user` :github, `given names` :given_names.
    # @param key [Symbol] a value's
    # @return [String]
    def self.field(key) = FIELDS.fetch(key) { key.name.tr("_", " ") }

    # +text+ without the spaces around it, Unicode's too (String#strip's are ASCII's alone).
    # @param text [String]
    # @return [String]
    def self.strip(text) = text.gsub(/\A[[:space:]]+|[[:space:]]+\z/, "")

    # +value+ as a Ruby string literal, as written whatever the locale (String#inspect escapes
    # what the locale cannot show): a quote, a backslash and an interpolation escaped.
    # @param value [String] a value of the gem's, checked
    # @return [String]
    def self.quote(value) = %("#{value.gsub(/["\\]|#(?=[{$@])/) { "\\#{it}" }}")

    # The value +key+ takes, an option's or an answer's: checked, or an Error saying why not.
    # @param key [Symbol] :author, :email, :github, :summary, :license, :given_names, :family_names,
    #   :alias, :orcid or :keywords
    # @param value [String, nil] as given; nil, none, is refused as "" is
    # @return [String] the value kept: a licence its choice (`MIT` mit, `Apache-2.0` apache), an ORCID
    #   iD its URL, keywords joined by ", "
    # @raise [Veragem::Error] +key+ cannot take it
    def self.check(key, value)
      value = utf8(key, value)
      return Citation.check(key, value) { |name, text| line(name, text) } if Citation::KEYS.include?(key)

      case key
      when :github then github(strip(value))
      when :license then License.check(strip(value))
      when :summary then Summary.check(text(field(key), value))
      else text(field(key), value)
      end
    end

    # +name+, and +values+: the author, email, github, summary, license and a citation's given and
    # family names, alias, ORCID iD and keywords (strings, but an email, given names or alias false,
    # --no-email's, --no-given-names', --no-alias', or nil for none), exe and citation (true for a
    # command line, for CITATION.cff), and badges (false for none in the README), as Options reads
    # them.
    # @param name [String] the gem's name, as given
    # @param values [Hash{Symbol => String, Boolean, nil}] the rest, as given
    # @return [Veragem::Project]
    # @raise [Veragem::Error] a value is refused
    def initialize(name, values)
      @name = Name.check(name)
      @author = Project.check(:author, values[:author])
      @email = optional(:email, values[:email])
      @github = Project.check(:github, values[:github])
      @summary = Project.check(:summary, values[:summary])
      @license = Project.check(:license, values[:license])
      extras(values)
    end

    # Whether it has a command line.
    # @return [Boolean]
    def exe? = @exe

    # Whether it has CITATION.cff.
    # @return [Boolean]
    def citation? = @citation

    # Whether its README shows badges.
    # @return [Boolean]
    def badges? = @badges

    # The file the gem requires, lib/'s: `my-gem`'s my/gem.
    # @return [String]
    def path = Name.path(name)

    # Its name, its words joined by `_` alone: its test's file name.
    # @return [String]
    def underscored = Name.underscored(name)

    # Its module, as `bundle gem` names it.
    # @return [String]
    def constant = modules.join("::")

    # Its modules, outermost first.
    # @return [Array<String>]
    def modules = Name.modules(name)

    # The SPDX identifiers of its licence.
    # @return [Array<String>]
    def licenses = License::SPDX.fetch(license)

    # The copyright's year: this one.
    # @return [Integer]
    def year = Time.now.year

    # Today in UTC, as CFF writes a date: CITATION.cff's date-released until `rake bump` sets a
    # release's, UTC's too.
    # @return [String]
    def today = Time.now.utc.strftime("%F")

    # +value+ as a YAML double-quoted string: JSON's, which YAML reads alike.
    # @param value [String] a value of the gem's, checked
    # @return [String]
    def yaml(value) = JSON.generate(value)

    # Markdown.text, for the templates.
    # @param value [String] a value of the gem's, checked
    # @return [String]
    def markdown(value) = Markdown.text(value)

    # Markdown.badge, for the templates.
    # @param label [String] the badge's left text
    # @param message [String] its right text
    # @param color [String] the right side's colour, a shields.io name
    # @return [String] the image's URL
    def badge(label, message, color) = Markdown.badge(label, message, color)

    # Project.quote, for the templates.
    # @param value [String] a value of the gem's, checked
    # @return [String]
    def quote(value) = Project.quote(value)

    # +body+ inside the gem's modules, each nested and indented, +doc+ a comment on the innermost and
    # the outer ones each a namespace's: one file documents them, as YARD would have it.
    # @param body [String] Ruby code
    # @param doc [String, nil] the comment
    # @return [String]
    def nest(body, doc: nil)
      *outer, inner = modules
      code = "#{"# #{doc}\n" if doc}module #{inner}\n#{indent(body)}end\n"
      outer.reverse.reduce(code) do |nested, mod|
        "#{"# The namespace of #{constant}.\n" if doc}module #{mod}\n#{indent(nested)}end\n"
      end
    end

    # +value+'s bytes as UTF-8, whatever their encoding (an argument's are binary where the locale's
    # encoding cannot read them), refused unless valid: every check after it takes valid UTF-8.
    # None (nil) is "", which each check refuses.
    private_class_method def self.utf8(key, value)
      value = value.to_s.dup.force_encoding(Encoding::UTF_8)
      raise Error, "invalid #{field(key)} #{value.inspect}: not UTF-8" unless value.valid_encoding?

      value
    end

    private_class_method def self.github(value)
      return value if GITHUB.match?(value)

      raise Error, "invalid #{field(:github)} #{value.inspect}: 1 to 39 ASCII letters, digits and inner single hyphens"
    end

    # A value the gemspec quotes: short enough for its line (RuboCop's 120 columns), and not one
    # RubyGems refuses as unfinished.
    private_class_method def self.text(field, value)
      line = line(field, value)
      raise Error, "invalid #{field}: too long, its Ruby string at most 100 characters" if quote(line).length > 100
      return line unless line.match?(/\A(TODO|FIXME)/)

      raise Error, "invalid #{field} #{line.inspect}: RubyGems refuses one starting TODO or FIXME"
    end

    # One line, its surrounding spaces stripped (Unicode's too), a character in it shown: not all
    # default-ignorable (a zero-width space, a BOM). U+FFFE and U+FFFF are outside YAML's printable
    # characters: CITATION.cff's.
    private_class_method def self.line(field, value)
      line = strip(value) unless value.match?(/[[:cntrl:]\u2028\u2029\uFFFE\uFFFF]/)
      return line if line&.match?(/[^[:space:]\p{DI}]/)

      raise Error, "invalid #{field} #{value.inspect}: one line of visible text"
    end

    private

    # What the gem holds beyond the library: a command line, a citation, the README's badges.
    def extras(values)
      @exe = values[:exe] == true
      @citation = values[:citation] == true
      @badges = values[:badges] != false
      Citation.check_values(values, citation?)
      cite(values) if citation?
    end

    # CITATION.cff's author is a person: the family names it needs, the rest it may have.
    def cite(values)
      family = values[:family_names]
      raise Error, "no family names: --family-names, CITATION.cff's author" unless family

      @given_names = optional(:given_names, values[:given_names])
      @family_names = Project.check(:family_names, family)
      @alias_name = optional(:alias, values[:alias])
      @orcid = optional(:orcid, values[:orcid])
      @keywords = optional(:keywords, values[:keywords])&.split(", ")
    end

    # A value OPTIONAL names: none, false or nil, is nil.
    def optional(key, value) = (Project.check(key, value) if value)

    # a blank line left blank, no trailing spaces
    def indent(code) = code.gsub(/^(?=.)/, "  ")
  end
end
