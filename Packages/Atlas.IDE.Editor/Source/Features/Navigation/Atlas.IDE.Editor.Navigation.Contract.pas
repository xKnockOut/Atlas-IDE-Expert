/// <summary>Vertrag des Features Sprünge: Rechnung und Dienste für das Hosting, Befehle für Menü, Tasten und
/// Befehlspalette.</summary>
/// <remarks>
/// Gehe zu Typdefinition (#399), Deklaration ⇄ Implementierung (#775), Sprung zum Gegenstück (#635) und nächster bzw.
/// vorheriger Befund (#509), qualifizierter Name am Cursor (#128). Die Rechnung des Gegenstücks steht in
/// Atlas.IDE.Editor.Navigation.Internals.JumpToMatch; die Composition des Features reicht sie dem Hosting.</remarks>
unit Atlas.IDE.Editor.Navigation.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.Problems;

type
  /// <summary>Gegenstück zur Stelle am Cursor. Zeilen und Zeichen 0-basiert.</summary>
  IAtlasMatchJump = interface
    ['{C0A3F7D9-2B18-4E65-8F4A-7D61B3E95C20}']
    /// <summary>Anfang der reihum folgenden Stelle; False ohne eindeutiges Gegenstück.</summary>
    function Target(const AText: string; ALine, ACharacter: Integer; out ATarget: TLspTextPosition): Boolean;
    /// <summary>Bereich vom Cursor bis zum Gegenstück einschließlich; False ohne eindeutiges Gegenstück.</summary>
    function Selection(const AText: string; ALine, ACharacter: Integer; out ARange: TLspRange): Boolean;
  end;

  /// <summary>Was die Sprünge aus dem Modul brauchen.</summary>
  TAtlasNavigationServices = record
    /// <summary>Gegenstück zur Stelle am Cursor (#635).</summary>
    MatchJump: IAtlasMatchJump;
    /// <summary>Befunde der offenen Dateien (#509); nil = keine.</summary>
    Problems: IAtlasProblemStore;
    /// <summary>Bei sichtbarem Fenster „Atlas-Prüfung“ (#909) geht „nächster Befund“ durch dessen gefilterte
    /// Liste; True = erledigt. Leer = nur die Datei.</summary>
    StepWindow: TFunc<Boolean, Boolean>;
  end;

  /// <summary>Qualifizierter Name am Cursor; False ohne Symbol, ohne Server oder Editor mit Meldung.</summary>
  TAtlasQualifiedNameHere = reference to function(out AName: string): Boolean;

  /// <summary>Befehle des Features; leer (Default), solange es nicht läuft.</summary>
  TAtlasNavigationActions = record
    /// <summary>Zur Definition des Typs am Cursor springen.</summary>
    TypeDefinition: TProc;
    /// <summary>Deklaration ⇄ Implementierung; ohne Gegenstück eine Zeile in der Meldungsansicht.</summary>
    ToggleMethod: TProc;
    /// <summary>Wie ToggleMethod; ohne Gegenstück False und keine Meldung (die Taste geht an die IDE).</summary>
    TryToggleMethod: TFunc<Boolean>;
    /// <summary>Sprung zum Gegenstück; mit True bis dorthin markieren.</summary>
    JumpToMatch: TProc<Boolean>;
    /// <summary>Nächster (True) bzw. vorheriger Befund.</summary>
    StepProblem: TProc<Boolean>;
    /// <summary>Qualifizierten Namen am Cursor in die Zwischenablage; mit True samt Parametern.</summary>
    CopyQualifiedName: TProc<Boolean>;
    /// <summary>Qualifizierter Name am Cursor ohne Parameter.</summary>
    QualifiedNameHere: TAtlasQualifiedNameHere;
    /// <summary>JumpToMatch, wenn gesetzt.</summary>
    procedure RunJumpToMatch(ASelect: Boolean);
    /// <summary>StepProblem, wenn gesetzt.</summary>
    procedure RunStepProblem(AForward: Boolean);
    /// <summary>CopyQualifiedName, wenn gesetzt.</summary>
    procedure RunCopyQualifiedName(AWithParameters: Boolean);
    /// <summary>QualifiedNameHere, wenn gesetzt; sonst False und ''.</summary>
    function RunQualifiedNameHere(out AName: string): Boolean;
  end;

implementation

{ TAtlasNavigationActions }

procedure TAtlasNavigationActions.RunJumpToMatch(ASelect: Boolean);
begin
  if Assigned(JumpToMatch) then
  begin
    JumpToMatch(ASelect);
  end;
end;

procedure TAtlasNavigationActions.RunStepProblem(AForward: Boolean);
begin
  if Assigned(StepProblem) then
  begin
    StepProblem(AForward);
  end;
end;

procedure TAtlasNavigationActions.RunCopyQualifiedName(AWithParameters: Boolean);
begin
  if Assigned(CopyQualifiedName) then
  begin
    CopyQualifiedName(AWithParameters);
  end;
end;

function TAtlasNavigationActions.RunQualifiedNameHere(out AName: string): Boolean;
begin
  AName := '';
  Result := Assigned(QualifiedNameHere) and QualifiedNameHere(AName);
end;

end.
