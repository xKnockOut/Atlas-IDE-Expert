/// <summary>Vertrag des Features Code-Aktionen: Befehle für die Shell, Regeln der Auswahl, Dienste von außen.</summary>
/// <remarks>
/// Code-Aktionen im Editor (#399) mit Vorschau (#663), abwählbaren Teilen (#2054) und Client-Befehlen: atlas.copyText,
/// atlas.openFile, atlas.goToPosition (#915), atlas.showSignatureHelp (#1007), atlas.showUnitRelations (#896) und
/// atlas.splitUnit (#2154). Die Umbaudialoge kommen als Dienst herein, alle übrigen Befehle gehen als
/// workspace/executeCommand an den Server.</remarks>
unit Atlas.IDE.Editor.CodeActions.Contract;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.CodeActions;

type
  {$SCOPEDENUMS ON}
  /// <summary>Client-Befehl einer Code-Aktion; None für alle anderen Befehle.</summary>
  TAtlasClientCommandKind = (None, CopyText, OpenFile, GoToPosition, SignatureHelp, UnitRelations, SplitUnit);
  {$SCOPEDENUMS OFF}

  /// <summary>Gelesener Client-Befehl mit seinen Argumenten.</summary>
  TAtlasClientCommand = record
    Kind: TAtlasClientCommandKind;
    /// <summary>Argumente vollständig; sonst tut der Befehl nichts.</summary>
    Complete: Boolean;
    /// <summary>CopyText: der Text; OpenFile: der Pfad der Datei.</summary>
    Text: string;
    /// <summary>GoToPosition und SignatureHelp, 0-basiert.</summary>
    Line: Integer;
    /// <summary>GoToPosition und SignatureHelp, 0-basiert.</summary>
    Character: Integer;
  end;

  /// <summary>Regeln der Code-Aktionen ohne Fenster und Server.</summary>
  IAtlasCodeActionRules = interface
    ['{5E0C7B1A-9D34-4F62-8A17-C3B6E92D405F}']
    /// <summary>Bevorzugte zuerst, sonst die Reihenfolge des Servers; gesperrte am Ende.</summary>
    function Ordered(const AFound: TArray<TLspCodeAction>): TArray<TLspCodeAction>;
    /// <summary>Erste freie Aktion mit der Kennung ATag (data.tag); False ohne.</summary>
    function FindTagged(const AFound: TArray<TLspCodeAction>; const ATag: string;
      out AAction: TLspCodeAction): Boolean;
    /// <summary>Gehört die Kennung ATag zu den Aktionen an uses-Einträgen (#621)?</summary>
    function IsUsesTag(const ATag: string): Boolean;
    /// <summary>Client-Befehl ACommand mit den Argumenten AArgumentsJson (JSON-Array).</summary>
    function ClientCommand(const ACommand, AArgumentsJson: string): TAtlasClientCommand;
  end;

  /// <summary>Umbaudialog zum Client-Befehl ACommand; False, wenn er zu keinem Umbau gehört.</summary>
  TAtlasActionRefactoring = reference to function(const ACommand, AArgumentsJson: string): Boolean;
  /// <summary>Teile einer Code-Aktion wählen (#2054); False bei Abbrechen.</summary>
  TAtlasActionPartsChoice = reference to function(const ATitle, AHint: string; const ATitles: TArray<string>;
    out AChosen: TArray<Boolean>): Boolean;

  /// <summary>Was die Befehle der Code-Aktionen von anderen Features und Modulen brauchen; ein leerer Eintrag tut
  /// nichts.</summary>
  TAtlasCodeActionServices = record
    /// <summary>Parameter-Hint an der Schreibmarke öffnen (#1007).</summary>
    SignatureHelp: TProc;
    /// <summary>Unit-Beziehungen der Unit im Editor zeigen (#896).</summary>
    UnitRelations: TProc;
    /// <summary>Dialog „Unit aufteilen“ zeigen (#2154).</summary>
    SplitUnit: TProc;
    /// <summary>Umbaudialoge.</summary>
    Refactoring: TAtlasActionRefactoring;
    /// <summary>Dialog für abwählbare Teile.</summary>
    ChooseParts: TAtlasActionPartsChoice;
  end;

  /// <summary>Nimmt gefundene Code-Aktionen entgegen.</summary>
  TAtlasFoundActionsProc = reference to procedure(const AFound: TArray<TLspCodeAction>);
  /// <summary>Nimmt eine Code-Aktion entgegen.</summary>
  TAtlasCodeActionProc = reference to procedure(const AAction: TLspCodeAction);
  /// <summary>Nimmt den Bereich eines Befunds und die Kennung der Aktion entgegen.</summary>
  TAtlasTaggedActionProc = reference to procedure(const ARange: TLspRange; const ATag: string);

  /// <summary>Befehle des Features; leer (Default), solange es nicht läuft. Die Run-Methoden tun dann nichts.</summary>
  TAtlasCodeActionCommands = record
    /// <summary>Code-Aktionen an der Auswahl der obersten Ansicht holen und zur Wahl stellen.</summary>
    Show: TProc;
    /// <summary>Gefundene Aktionen zur Wahl stellen wie Show, etwa für ein nicht sichtbares Mitglied aus der
    /// Vervollständigung (#2108); ohne Aktion eine Meldung.</summary>
    Offer: TAtlasFoundActionsProc;
    /// <summary>Code-Aktion anwenden: erst die Änderung, dann der Befehl; auch für das Erzeugen-Menü (#719).</summary>
    Apply: TAtlasCodeActionProc;
    /// <summary>Code-Aktion mit einer Kennung für einen Bereich der oberen Datei holen und anwenden, etwa „Entfernen“
    /// aus dem Tooltip eines uses-Eintrags (#621).</summary>
    ApplyTagged: TAtlasTaggedActionProc;
    /// <summary>Ruft Offer, wenn gesetzt.</summary>
    procedure RunOffer(const AFound: TArray<TLspCodeAction>);
    /// <summary>Ruft Apply, wenn gesetzt.</summary>
    procedure RunApply(const AAction: TLspCodeAction);
    /// <summary>Ruft ApplyTagged, wenn gesetzt.</summary>
    procedure RunApplyTagged(const ARange: TLspRange; const ATag: string);
  end;

implementation

{ TAtlasCodeActionCommands }

procedure TAtlasCodeActionCommands.RunOffer(const AFound: TArray<TLspCodeAction>);
begin
  if Assigned(Offer) then
  begin
    Offer(AFound);
  end;
end;

procedure TAtlasCodeActionCommands.RunApply(const AAction: TLspCodeAction);
begin
  if Assigned(Apply) then
  begin
    Apply(AAction);
  end;
end;

procedure TAtlasCodeActionCommands.RunApplyTagged(const ARange: TLspRange; const ATag: string);
begin
  if Assigned(ApplyTagged) then
  begin
    ApplyTagged(ARange, ATag);
  end;
end;

end.
