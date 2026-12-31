# frozen_string_literal: true

require "test_helper"

class TestGit < Minitest::Test
  include Veragem::TestSupport

  def test_its_output_as_bytes
    in_tmpdir do |dir|
      Veragem::Git.run(dir, "init", "--quiet")
      output = Veragem::Git.output(dir, "rev-parse", "--git-dir")

      assert_equal [".git\n", Encoding::BINARY], [output, output.encoding]
    end
  end

  # as `git add` writes them: the ids its index holds
  def test_the_ids_are_the_indexs
    in_tmpdir do |dir|
      Veragem::Git.run(dir, "init", "--quiet")
      %w[a b].each { File.binwrite(File.join(dir, it), "#{it}\n") }
      Veragem::Git.run(dir, "add", "a", "b")
      indexed = Veragem::Git.output(dir, "ls-files", "--format=%(path) %(objectname)").lines(chomp: true)

      assert_equal indexed.to_h(&:split), Veragem::Git.ids(dir, %w[a b])
      assert_empty Veragem::Git.ids(dir, [])
    end
  end

  def test_a_failure_says_which
    in_tmpdir do |dir|
      [-> { Veragem::Git.run(dir, "no", "such") }, -> { Veragem::Git.output(dir, "no", "such") }].each do |call|
        assert_equal "git no such failed in #{dir}", assert_raises(Veragem::Error, &call).message
      end
    end
  end

  def test_without_git_it_says_so
    in_tmpdir do |dir|
      with_env("PATH" => "") do
        [-> { Veragem::Git.run(dir, "status") }, -> { Veragem::Git.output(dir, "status") }].each do |call|
          assert_equal "cannot run git in #{dir}", assert_raises(Veragem::Error, &call).message
        end
      end
    end
  end

  # as `git add` hashes it there, and written
  def test_an_id_is_of_bytes_at_a_path
    in_tmpdir do |dir|
      Veragem::Git.run(dir, "init", "--quiet")
      File.binwrite(File.join(dir, "a"), "a\n")
      id = Veragem::Git.id(dir, "a", "a\n")

      assert_equal Veragem::Git.ids(dir, ["a"]).fetch("a"), id
      assert Veragem::Git.object?(dir, id)
      refute Veragem::Git.object?(dir, "0" * 40)
      assert_equal "a\n", Veragem::Git.output(dir, "cat-file", "blob", id)
    end
  end

  # a git a signal kills has no status: no object it read
  def test_an_object_git_is_killed_reading_is_none
    skip "Windows runs no shell script as git" if Gem.win_platform?
    in_tmpdir do |dir|
      File.write(File.join(dir, "git"), "#!/bin/sh\nkill -KILL $$\n")
      File.chmod(0o755, File.join(dir, "git"))
      path = "#{dir}#{File::PATH_SEPARATOR}#{ENV.fetch("PATH")}"

      assert_same false, with_env("PATH" => path) { Veragem::Git.object?(dir, "0" * 40) }
    end
  end

  def test_input_is_given
    in_tmpdir do |dir|
      assert_equal "a\n", Veragem::Git.output(dir, "stripspace", input: "a\n\n")
    end
  end

  # a git that dies before it reads its input (a bad config) fails, not one that cannot run: more
  # than a pipe holds, its write refused
  def test_a_git_that_reads_no_input_fails
    in_tmpdir do |dir|
      Veragem::Git.run(dir, "init", "--quiet")
      File.write(File.join(dir, ".git", "config"), "[bad\n", mode: "a")
      error = assert_raises(Veragem::Error) do
        capture_subprocess_io { Veragem::Git.output(dir, "hash-object", "--stdin", input: "a" * (1 << 20)) }
      end

      assert_equal "git hash-object --stdin failed in #{dir}", error.message
    end
  end

  # in the index, whatever the file system's mode; none, nothing
  def test_files_are_staged_executable
    in_tmpdir do |dir|
      Veragem::Git.run(dir, "init", "--quiet")
      File.binwrite(File.join(dir, "a"), "a\n")
      Veragem::Git.executable(dir, [])
      Veragem::Git.executable(dir, ["a"])

      assert_equal "100755 a", Veragem::Git.output(dir, "ls-files", "--format=%(objectmode) %(path)").chomp
    end
  end
end
