# frozen_string_literal: true

require_relative 'test_helper'

context 'Helpers' do
  context 'URI Encoding' do
    test 'should URI encode non-word characters generally' do
      given = ' !*/%&?\\='
      expect = '%20%21%2A%2F%25%26%3F%5C%3D'
      assert_equal expect, (Asciidoctor::Helpers.encode_uri_component given)
    end

    test 'should not URI encode select non-word characters' do
      # NOTE Ruby 2.5 and up stopped encoding ~
      given = '-.'
      expect = given
      assert_equal expect, (Asciidoctor::Helpers.encode_uri_component given)
    end
  end

  context 'URIs and Paths' do
    test 'rootname should return file name without extension' do
      assert_equal 'main', (Asciidoctor::Helpers.rootname 'main.adoc')
      assert_equal 'docs/main', (Asciidoctor::Helpers.rootname 'docs/main.adoc')
    end

    test 'rootname should file name if it has no extension' do
      assert_equal 'main', (Asciidoctor::Helpers.rootname 'main')
      assert_equal 'docs/main', (Asciidoctor::Helpers.rootname 'docs/main')
    end

    test 'rootname should file name if it ends in dot' do
      assert_equal 'main.', (Asciidoctor::Helpers.rootname 'main.')
      assert_equal 'docs/main.', (Asciidoctor::Helpers.rootname 'docs/main.')
    end

    test 'rootname should ignore dot not in last segment' do
      assert_equal 'include.d/main', (Asciidoctor::Helpers.rootname 'include.d/main')
      assert_equal 'include.d/main', (Asciidoctor::Helpers.rootname 'include.d/main.adoc')
    end

    test 'basename should return last file segment' do
      assert_equal 'main.adoc', (Asciidoctor::Helpers.basename 'main.adoc')
      assert_equal 'main.adoc', (Asciidoctor::Helpers.basename 'docs/main.adoc')
      assert_equal '', (Asciidoctor::Helpers.basename '.')
      assert_equal '', (Asciidoctor::Helpers.basename '..')
      assert_equal '', (Asciidoctor::Helpers.basename 'docs/.')
      assert_equal '', (Asciidoctor::Helpers.basename 'docs/..')
    end

    test 'basename should drop extname if requested' do
      assert_equal 'main', (Asciidoctor::Helpers.basename 'main.adoc', true)
      assert_equal 'main.', (Asciidoctor::Helpers.basename 'main.', true)
      assert_equal 'main', (Asciidoctor::Helpers.basename 'main.adoc', '.adoc')
      assert_equal '', (Asciidoctor::Helpers.basename '.', true)
      assert_equal '', (Asciidoctor::Helpers.basename '..', true)
      assert_equal '', (Asciidoctor::Helpers.basename 'main/.', true)
      assert_equal '', (Asciidoctor::Helpers.basename 'main/..', true)
      assert_equal '', (Asciidoctor::Helpers.basename '..png', true)
      assert_equal '', (Asciidoctor::Helpers.basename '...png', true)
    end

    test 'extname? should return whether path contains an extname' do
      assert Asciidoctor::Helpers.extname? 'document.adoc'
      assert Asciidoctor::Helpers.extname? 'path/to/document.adoc'
      refute Asciidoctor::Helpers.extname? 'basename'
      refute Asciidoctor::Helpers.extname? 'include.d/basename'
      refute Asciidoctor::Helpers.extname? 'path.'
      refute Asciidoctor::Helpers.extname? '.'
      refute Asciidoctor::Helpers.extname? '/.'
      refute Asciidoctor::Helpers.extname? '..'
      refute Asciidoctor::Helpers.extname? '/..'
    end

    test 'extname should return file extension' do
      assert_equal '.adoc', (Asciidoctor::Helpers.extname 'document.adoc')
      assert_equal '.adoc', (Asciidoctor::Helpers.extname 'path/to/document.adoc')
      assert_equal '', (Asciidoctor::Helpers.extname 'basename')
      assert_equal '', (Asciidoctor::Helpers.extname 'include.d/basename')
      assert_equal '', (Asciidoctor::Helpers.extname 'path.')
      assert_equal '', (Asciidoctor::Helpers.extname '.')
      assert_equal '', (Asciidoctor::Helpers.extname '..')
      assert_equal '', (Asciidoctor::Helpers.extname 'path/.')
      assert_equal '', (Asciidoctor::Helpers.extname 'path/..')
      assert_nil (Asciidoctor::Helpers.extname 'basename', nil)
    end

    test 'ImageDataUriRx should recognize an empty data URI' do
      input = 'data:image/png;base64,'
      assert_match Asciidoctor::ImageDataUriRx, input
    end

    test 'ImageDataUriRx should recognize a valid data URI' do
      input = 'data:image/gif;base64,R0lGODlhAQABAIAAAAUEBAAAACwAAAAAAQABAAACAkQBADs='
      assert_match Asciidoctor::ImageDataUriRx, input
    end

    test 'ImageDataUriRx should not recognize an invalid data URI' do
      input = 'data:image/ppm;base64,yadayadayada'
      refute_match Asciidoctor::ImageDataUriRx, input
    end

    test 'UriSniffRx should detect URIs' do
      assert_match Asciidoctor::UriSniffRx, 'http://example.com'
      assert_match Asciidoctor::UriSniffRx, 'https://example.com'
      assert_match Asciidoctor::UriSniffRx, 'data:image/gif;base64,R0lGODlhAQABAIAAAAUEBAAAACwAAAAAAQABAAACAkQBADs='
    end

    test 'UriSniffRx should not detect an absolute Windows path as a URI' do
      refute_match Asciidoctor::UriSniffRx, 'c:/sample.adoc'
      refute_match Asciidoctor::UriSniffRx, 'c:\\sample.adoc'
    end

    test 'uriish? should not detect a classloader path as a URI on JRuby' do
      input = 'uri:classloader:/sample.png'
      assert_match Asciidoctor::UriSniffRx, input
      if jruby?
        refute Asciidoctor::Helpers.uriish? input
      else
        assert Asciidoctor::Helpers.uriish? input
      end
    end

    test 'UriSniffRx should not detect URI that does not start on first line' do
      refute_match Asciidoctor::UriSniffRx, %(text\nhttps://example.org)
    end
  end

  context 'Type Resolution' do
    test 'should get class for top-level class name' do
      clazz = Asciidoctor::Helpers.class_for_name 'String'
      refute_nil clazz
      assert_equal String, clazz
    end

    test 'should get class for class name in module' do
      clazz = Asciidoctor::Helpers.class_for_name 'Asciidoctor::Document'
      refute_nil clazz
      assert_equal Asciidoctor::Document, clazz
    end

    test 'should get class for class name resolved from root' do
      clazz = Asciidoctor::Helpers.class_for_name '::Asciidoctor::Document'
      refute_nil clazz
      assert_equal Asciidoctor::Document, clazz
    end

    test 'should raise exception if cannot find class for name' do
      ex = assert_raises NameError do
        Asciidoctor::Helpers.class_for_name 'InvalidModule::InvalidClass'
      end
      assert_match %r/^Could not resolve class for name: InvalidModule::InvalidClass$/, ex.message
    end

    test 'should raise exception if constant name is invalid' do
      ex = assert_raises NameError do
        Asciidoctor::Helpers.class_for_name 'foobar'
      end
      assert_match %r/^Could not resolve class for name: foobar$/, ex.message
    end

    test 'should raise exception if class not found in scope' do
      ex = assert_raises NameError do
        Asciidoctor::Helpers.class_for_name 'Asciidoctor::Extensions::String'
      end
      assert_match %r/^Could not resolve class for name: Asciidoctor::Extensions::String/, ex.message
    end

    test 'should raise exception if name resolves to module' do
      ex = assert_raises NameError do
        Asciidoctor::Helpers.class_for_name 'Asciidoctor::Extensions'
      end
      assert_match %r/^Could not resolve class for name: Asciidoctor::Extensions/, ex.message
    end

    test 'should resolve class if class is given' do
      clazz = Asciidoctor::Helpers.resolve_class Asciidoctor::Document
      refute_nil clazz
      assert_equal Asciidoctor::Document, clazz
    end

    test 'should resolve class if class from string' do
      clazz = Asciidoctor::Helpers.resolve_class 'Asciidoctor::Document'
      refute_nil clazz
      assert_equal Asciidoctor::Document, clazz
    end

    test 'should not resolve class if not in scope' do
      ex = assert_raises NameError do
        Asciidoctor::Helpers.resolve_class 'Asciidoctor::Extensions::String'
      end
      assert_match %r/^Could not resolve class for name: Asciidoctor::Extensions::String$/, ex.message
    end
  end

  context 'Require Library' do
    test 'should include backtrace in LoadError thrown by Helpers.require_library' do
      ex = assert_raises LoadError do
        Asciidoctor::Helpers.require_library 'does-not-exist'
      end
      expected_message = %(asciidoctor: FAILED: required gem 'does-not-exist' is not available. Processing aborted.)
      expected_cause_message = %r/^(?:no such file to load|cannot load such file) -- does-not-exist$/
      assert_equal expected_message, ex.message
      assert_match expected_cause_message, ex.cause.message
      if (ex.respond_to? :full_message) && !jruby?
        assert_match %r/helpers\.rb.*in.*require_library/, ex.full_message
        assert_match %r/(?:no such file to load|cannot load such file) -- does-not-exist/, ex.full_message
      else
        assert_match %r/helpers\.rb.*in.*require_library/, (ex.backtrace.join ?\n)
        assert_match %r/helpers\.rb.*in.*require_library/, (ex.cause.backtrace.join ?\n)
      end
    end
  end

  context 'Roman Numeral Conversion' do
    test 'should convert integer to roman numeral' do
      assert_equal 'I', (Asciidoctor::Helpers.int_to_roman 1)
      assert_equal 'IV', (Asciidoctor::Helpers.int_to_roman 4)
      assert_equal 'LXIV', (Asciidoctor::Helpers.int_to_roman 64)
    end

    test 'should convert roman numeral to integer' do
      assert_equal 1, (Asciidoctor::Helpers.roman_to_int 'I')
      assert_equal 4, (Asciidoctor::Helpers.roman_to_int 'IV')
      assert_equal 64, (Asciidoctor::Helpers.roman_to_int 'LXIV')
    end
  end
end
