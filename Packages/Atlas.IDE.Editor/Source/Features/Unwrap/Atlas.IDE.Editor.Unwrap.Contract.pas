/// <summary>Vertrag von „Umschließung entfernen“: Einträge der Antwort, Stücke der Vorschau und Rechnungen.</summary>
/// <remarks>
/// Vertrag von „Umschließung entfernen“ (#657): Einträge der Antwort, Stücke der Vorschau und die Rechnungen, die
/// der Editorteil (Atlas.IDE.Editor.Unwrap.Hosting.Command, .Hosting.Window) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Unwrap.Internals.Answer; Atlas.IDE.Editor.Unwrap.Providers.Answer stellt das als
/// IAtlasUnwrapAnswers bereit.
/// </remarks>
unit Atlas.IDE.Editor.Unwrap.Contract;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits;

const
  /// <summary>Befehl des Servers.</summary>
  cAtlasUnwrapCommand = 'atlas.server.unwrap';

type
  TAtlasUnwrapEntry = record
    /// <summary>Konstrukt: beginEnd, tryFinally, tryExcept, ifThen, withDo, forDo, whileDo, repeatUntil, ifdef,
    /// region.</summary>
    Kind: string;
    /// <summary>Variante: body, keepFinally, dropFinally, then, else, branch; '' ohne Variante.</summary>
    VariantKind: string;
    /// <summary>Nummer des Zweigs ab 0 bei Direktiven.</summary>
    Branch: Integer;
    /// <summary>Zahl der Varianten des Konstrukts.</summary>
    VariantCount: Integer;
    /// <summary>Hinweis: multipleRaise, loopVariable, withUnresolved oder ''.</summary>
    Note: string;
    NoteText: string;
    /// <summary>Erste Zeile des Konstrukts ab 0.</summary>
    Line: Integer;
    Edits: TArray<TLspTextEdit>;
    Keep: TArray<TLspRange>;
    Remove: TArray<TLspRange>;
    /// <summary>Lässt sich übernehmen (hat Edits)?</summary>
    function Available: Boolean;
  end;

  /// <summary>Stück einer Zeile in der Vorschau, Zeichen ab 0, Ende ausschließlich.</summary>
  TAtlasUnwrapSpan = record
    Start: Integer;
    Stop: Integer;
    Keep: Boolean;
  end;

  /// <summary>Rechnungen des Features für den Editorteil.</summary>
  IAtlasUnwrapAnswers = interface
    ['{63F0C8A1-7B4E-4D2A-9C5E-2E1B7A9D4F60}']
    /// <summary>[uri, position, Einrückungsbreite]; AIndentWidth &lt;= 0 = Formatierstil des Servers.</summary>
    function Arguments(const AUri: string; ALine, ACharacter, AIndentWidth: Integer): string;
    /// <summary>Einträge aus der Antwort; nil bei leerer oder fremder Antwort.</summary>
    function ReadEntries(const AAnswer: TJSONValue): TArray<TAtlasUnwrapEntry>;
    /// <summary>Genau ein Konstrukt mit einer Variante: Die Liste entfällt, die Vorschau erscheint direkt.</summary>
    function SingleEntry(const AEntries: TArray<TAtlasUnwrapEntry>): Boolean;
    /// <summary>Erster übernehmbarer Eintrag ab AFrom in Richtung ADelta (ringsum); -1 ohne.</summary>
    function NextAvailable(const AEntries: TArray<TAtlasUnwrapEntry>; AFrom, ADelta: Integer): Integer;
    /// <summary>Stücke der Vorschau in Zeile ALine (ab 0), nach Anfang sortiert.</summary>
    function SpansOnLine(const AEntry: TAtlasUnwrapEntry; ALine: Integer): TArray<TAtlasUnwrapSpan>;
    /// <summary>Erste und letzte Zeile der Vorschau; False ohne Bereiche.</summary>
    function LineSpan(const AEntry: TAtlasUnwrapEntry; out AFirst, ALast: Integer): Boolean;
    /// <summary>Die Edits des Eintrags als Änderung an AFileName.</summary>
    function EditOf(const AEntry: TAtlasUnwrapEntry; const AFileName: string): TLspWorkspaceEdit;
    /// <summary>Umschließung entfernen gibt es in Pascal-Quelltexten (.pas, .dpr, .dpk, .inc).</summary>
    function Handles(const AFileName: string): Boolean;
  end;

  /// <summary>Befehle des Features für Tasten, Menü und Editor-Ereignisse; leer (Default), solange das Feature nicht
  /// läuft. Die Composition des Features füllt sie aus dem Hosting.</summary>
  TAtlasUnwrapActions = record
    /// <summary>Befehl „Umschließung entfernen“.</summary>
    Command: TProc;
    /// <summary>Beim Wechsel der Ansicht schließen.</summary>
    Dismiss: TProc;
    /// <summary>Jede Änderung schließt.</summary>
    Modified: TProc;
  end;

implementation

{ TAtlasUnwrapEntry }

function TAtlasUnwrapEntry.Available: Boolean;
begin
  Result := Length(Edits) > 0;
end;

end.
