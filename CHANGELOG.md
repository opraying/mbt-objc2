# Changelog

## [0.9.7] - 2026-12-12

_Milestone m0: unpublished._

All notable changes to this project are documented here. The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

## 0.9.7

- AppKit: `NSView::set_static_text`, `convert_layer_point_from_view`, the cursor setter and the responder hooks passed their object arguments through `objc2_clone_gc_handle` into an `#external` `NullableObject`, which is never released, so each call leaked the wrapper and kept the Objective-C object alive (one `NSAttributedString`, ~208 B, per label text change). They now pass the borrowed `Object` (`object_or_none` for `None`).

## 0.9.3

- Version currently recorded in `moon.mod`. Earlier changes are in the git history.

