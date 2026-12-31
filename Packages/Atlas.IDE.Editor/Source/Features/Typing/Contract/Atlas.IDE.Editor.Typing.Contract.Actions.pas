/// <summary>Vertrag der Tipphilfen für Tasten, Menü und Editor-Ereignisse: die Aktionen, die das Hosting
/// bereitstellt.</summary>
/// <remarks>
/// Vertrag der Tipphilfen für Tasten, Menü und Editor-Ereignisse (#3093): Muster fortsetzen (#671), Schattentext
/// (#1890), intelligentes Einrücken (#1827), Einfügen mit uses (#515), Blockkommentar (#703), neue Zeile (#700),
/// Anweisung vervollständigen (#697), gelernte Vorschläge und Einfügen als Delphi-Typen (#2558). Die Composition des
/// Features füllt TAtlasTypingActions aus dem Hosting.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.Actions;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Typing.Contract.NewLine;

type
  /// <summary>Ereignis einer Editoransicht (IOTAEditView als IInterface; der Vertrag kennt die Open Tools API
  /// nicht).</summary>
  TAtlasTypingViewEvent = TProc<IInterface>;
  TAtlasTypingNewLine = reference to procedure(ADirection: TAtlasNewLineDirection);

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasTypingActions = record
    /// <summary>Vorschläge von Muster, Schattentext und Einfügen gelten nur in ihrer Ansicht.</summary>
    PatternDismiss: TProc;
    GhostDismiss: TProc;
    SmartPasteDismiss: TProc;
    /// <summary>Jede Änderung: Vorschläge verwerfen, Enter erkennen, begin zurückrücken, Einfügen prüfen.</summary>
    PatternModified: TProc;
    EnterModified: TAtlasTypingViewEvent;
    SmartIndentModified: TAtlasTypingViewEvent;
    GhostModified: TProc;
    SmartPasteModified: TProc;
    ToggleBlockComment: TProc;
    CompleteStatement: TProc;
    NewLine: TAtlasTypingNewLine;
    /// <summary>Gelernte Vorschläge eingeschaltet?</summary>
    LearnedEnabled: TFunc<Boolean>;
    /// <summary>Befehl „Gelernte Vorschläge anzeigen …“.</summary>
    ShowLearned: TProc;
    /// <summary>Strg+Z direkt nach der Einrückung beim Tippen (#3325); False gibt die Taste weiter.</summary>
    TryUndoIndent: TFunc<Boolean>;
    /// <summary>Befehl „Einfügen als Delphi-Typen …“ (#2558).</summary>
    PasteAs: TProc;
    /// <summary>NewLine, wenn gesetzt.</summary>
    procedure RunNewLine(ADirection: TAtlasNewLineDirection);
    /// <summary>LearnedEnabled gesetzt und wahr?</summary>
    function IsLearnedEnabled: Boolean;
  end;

implementation

{ TAtlasTypingActions }

procedure TAtlasTypingActions.RunNewLine(ADirection: TAtlasNewLineDirection);
begin
  if Assigned(NewLine) then
  begin
    NewLine(ADirection);
  end;
end;

function TAtlasTypingActions.IsLearnedEnabled: Boolean;
begin
  Result := Assigned(LearnedEnabled) and LearnedEnabled();
end;

end.
