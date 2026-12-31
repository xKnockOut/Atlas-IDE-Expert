/// <summary>Vertrag von „Kommentar beim Enter fortsetzen“: Einstellungen, Änderung und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>
/// Vertrag von „Kommentar beim Enter fortsetzen“ (#696): die Typen und Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.CommentContinuation) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Internals.CommentContinuation; Atlas.IDE.Editor.Typing.Providers.CommentContinuation stellt
/// das als IAtlasCommentContinuationRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.CommentContinuation;

interface

uses
  System.SysUtils;

type
  TAtlasCommentOptions = record
    /// <summary>"//"-Zeilen fortsetzen ("///" immer).</summary>
    LineComments: Boolean;
    /// <summary>Aufzählungszeichen übernehmen und hochzählen.</summary>
    Lists: Boolean;
    /// <summary>Präfix in Blockkommentaren, etwa ' * '; leer = nur Einrückung.</summary>
    BlockPrefix: string;
    /// <summary>Vorgabe: //-Zeilen und Aufzählungen fortsetzen, in Blockkommentaren nur die Einrückung.</summary>
    class function Defaults: TAtlasCommentOptions; static;
  end;

  /// <summary>Ersetzt OldCount Zeilen ab StartLine durch Lines; danach steht der Cursor in CursorLine,
  /// CursorCharacter (0-basiert).</summary>
  TAtlasCommentEdit = record
    StartLine: Integer;
    OldCount: Integer;
    Lines: TArray<string>;
    CursorLine: Integer;
    CursorCharacter: Integer;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasCommentContinuationRules = interface
    ['{0B4F7454-476C-4E24-9795-674E7E971D57}']
    /// <summary>Nach Enter: ALine, ACharacter ist der Cursor in der neuen Zeile. False, wenn nichts zu tun ist.
    /// </summary>
    function OnEnter(const AText: string; ALine, ACharacter: Integer; const AOptions: TAtlasCommentOptions;
      out AEdit: TAtlasCommentEdit): Boolean;
  end;

implementation

class function TAtlasCommentOptions.Defaults: TAtlasCommentOptions;
begin
  Result.LineComments := True;
  Result.Lists := True;
  Result.BlockPrefix := '';
end;

end.
