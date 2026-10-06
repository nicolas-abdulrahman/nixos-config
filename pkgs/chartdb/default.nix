{ pkgs ? import <nixpkgs> {} }:

pkgs.callPackage ./chartdb.nix {}
