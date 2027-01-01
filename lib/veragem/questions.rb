# frozen_string_literal: true

module Veragem
  # A terminal's questions for what no option gives: each offers its default, which an empty answer
  # takes, and is asked again until the answer passes the check the project's value would.
  class Questions
    # Each value's question, in the order asked; the name's comes first.
    QUESTIONS = {
      exe: "A command line, exe/%<name>s (y/n)",
      citation: "A citation file, CITATION.cff (y/n)",
      badges: "Badges in the README (y/n)",
      license: "License (#{License::CHOICES})",
      summary: "Summary",
      author: "Author",
      family_names: "Family names, CITATION.cff's",
      given_names: "Given names, CITATION.cff's",
      orcid: "ORCID iD, CITATION.cff's",
      keywords: "Keywords, comma-separated, CITATION.cff's",
      email: "Email",
      github: "GitHub user",
      alias: "Alias, CITATION.cff's"
    }.freeze
    # A yes-or-no question's answers, in any case.
    YES = { "y" => true, "yes" => true, "n" => false, "no" => false }.freeze
    private_constant :QUESTIONS, :YES

    # Whether +text+ is "-", an optional question's none, its spaces around it stripped as a value's
    # are (Project.strip).
    # @param text [String] an answer or an option's value, its bytes as given
    # @return [Boolean]
    def self.none?(text)
      text = text.dup.force_encoding(Encoding::UTF_8)
      text.valid_encoding? && Project.strip(text) == "-"
    end

    # Questions on +output+, answered on +input+, for a gem generated into +dir+.
    # @param input [#gets, #tty?] where the answers are typed
    # @param output [#print, #puts] where the questions are shown
    # @param dir [String] where the gem is to be generated
    # @param git [Hash{Symbol => String}] each value's git config key, which a refusal of the default
    #   git gives names
    # @return [Veragem::Questions]
    def initialize(input, output, dir, git: {})
      @input = input
      @output = output
      @dir = dir
      @git = git
    end

    # The name, +given+ or else asked for: checked as far as it, +exe+ and +citation+ decide, before
    # the rest.
    # @param given [String, nil] the name the arguments give
    # @param exe [Boolean] whether --exe is given
    # @param citation [Boolean] whether --citation, or a citation's value, is given
    # @return [String]
    # @raise [Veragem::Error] +given+ is refused, nothing is answered, or the terminal cannot be asked
    def name(given, exe:, citation:)
      return check_name(given, exe, citation) if given

      ask("Gem name", check: -> { check_name(it, exe, citation) }) #: String
    end

    # +given+ (the options) and the answers to the rest, +defaults+ offered; a citation's values asked
    # only for a citation, the author's words offered for its names, the GitHub user for its alias.
    # @param name [String] the gem's, checked
    # @param given [Hash{Symbol => String, Boolean}] the options' values
    # @param defaults [Hash{Symbol => String}] git's and Options' own
    # @return [Hash{Symbol => String, Boolean, nil}] a value for each key asked, nil for none
    # @raise [Veragem::Error] nothing is answered, or the terminal cannot be asked
    def values(name, given, defaults)
      values = given.dup #: Hash[Symbol, String | bool | nil]
      QUESTIONS.except(*given.keys).each do |key, question|
        next if Citation::KEYS.include?(key) && values[:citation] != true

        check = -> { answer(key, it, name, values) }
        offer = default(key, defaults, values)
        values[key] = ask(format(question, name:), offer,
                          from: source(key), check:, optional: Project::OPTIONAL.key?(key))
      end
      values #: Project::values
    end

    private

    def check_name(name, exe, citation) = Generator.check(name, exe:, citation:, target: File.join(@dir, name))

    def answer(key, text, name, values)
      case key
      when :exe then yes?(text).tap { Generator.check_name(name, it) }
      when :badges then yes?(text)
      when :citation
        yes?(text).tap do |cited|
          Citation.check_values(values, cited)
          Citation.check_name(name, cited)
        end
      else Project.check(key, text)
      end
    end

    # The answer, or the default, through +check+; asked again, saying why, when there is neither, or
    # the check fails, but an +optional+ one is nil -- and "-" its none, which a default would take
    # otherwise.
    def ask(question, default = nil, check:, from: "the default", optional: false)
      default = offered(question, default, from, check)
      loop do
        reply = read(question, default, optional) || default
        return if optional && (reply.nil? || Questions.none?(reply))

        value = reply.nil? ? unanswered(question) : checked(question, reply, check)
        return value unless value.nil?
      end
    end

    # +default+ if it passes +check+: one refused, said why and where it is from, is not offered.
    def offered(question, default, from, check)
      default unless default.nil? || checked(question, default, check, " (#{from}, not offered)").nil?
    end

    # A line's text, nil when empty: its bytes as UTF-8 (whatever the locale's encoding), or as bytes
    # where they are no UTF-8, as an argument's; stripped after, as Project strips a value.
    def read(question, default, optional)
      line = terminal(question) do
        @output.print "#{question}#{" (- for none)" if optional}#{" [#{default}]" if default}: "
        @input.gets.tap { @output.puts unless it }
      end
      raise Error, "no answer to #{question}" unless line

      text = line.dup.force_encoding(Encoding::UTF_8)
      answer = Project.strip(text.valid_encoding? ? text : text.b)
      answer unless answer.empty?
    end

    # neither an answer nor a default: said so, and nil, as a refusal is
    def unanswered(question)
      terminal(question) { @output.puts "an answer is required" }
      nil
    end

    def checked(question, answer, check, note = "")
      check.call(answer)
    rescue Error => e
      terminal(question) { @output.puts "#{e}#{note}" }
      nil
    end

    # The block's reading or writing of the terminal: one that fails cannot ask +question+, unlike a
    # check's own failure.
    def terminal(question)
      yield
    rescue SystemCallError, IOError, EncodingError => e
      raise Error, "cannot ask #{question}: #{e}"
    end

    def yes?(answer) = YES.fetch(answer.downcase) { raise Error, "y or n" }

    def default(key, defaults, values) = Citation.default(key, values) || { exe: "n", badges: "y", **defaults }[key]

    # where a default is from, as a refusal of it says
    def source(key) = @git[key] ? "git config #{@git[key]}" : "the default"
  end
end
