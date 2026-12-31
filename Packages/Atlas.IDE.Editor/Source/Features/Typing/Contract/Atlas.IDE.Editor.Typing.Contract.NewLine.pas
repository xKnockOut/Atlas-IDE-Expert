/// <summary>Vertrag von „Neue Zeile ober- oder unterhalb“: Einstellungen, Ergebnis und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>
/// Vertrag von „Neue Zeile ober- oder unterhalb“ (#700): die Typen und Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.NewLine) braucht. Gerechnet wird in Atlas.IDE.Editor.Typing.Internals.NewLine;
/// Atlas.IDE.Editor.Typing.Providers.NewLine stellt das als IAtlasNewLineRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.NewLine;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Editor.Typing.Contract.CommentContinuation;

type
  {$SCOPEDENUMS ON}
  TAtlasNewLineDirection = (Below, Above);
  {$SCOPEDENUMS OFF}

  TAtlasNewLineOptions = record
    /// <summary>Eine Einzugsebene in Zeichen (Blockeinzug der IDE).</summary>
    IndentWidth: Integer;
    /// <summary>Mehrzeilige Anweisungen als Ganzes (keys.newLineAround.statementAware).</summary>
    StatementAware: Boolean;
    /// <summary>Kommentare fortsetzen (#696 an).</summary>
    ContinueComments: Boolean;
    Comments: TAtlasCommentOptions;
    /// <summary>Vorgaben: Einzug 2, StatementAware, Kommentare fortsetzen.</summary>
    class function Defaults: TAtlasNewLineOptions; static;
  end;

  TAtlasNewLineResult = record
    /// <summary>Text mit der neuen Zeile.</summary>
    Lines: TArray<string>;
    /// <summary>Index der neuen Zeile in Lines (0-basiert).</summary>
    Line: Integer;
    /// <summary>Inhalt der neuen Zeile (Einzug, gegebenenfalls Kommentarpräfix).</summary>
    Text: string;
    /// <summary>Cursor danach.</summary>
    Cursor: TLspTextPosition;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasNewLineRules = interface
    ['{86A3E5F3-31B0-4EB0-9BEA-599A534120C7}']
    /// <summary>Fügt neben der Cursorzeile ALine (0-basiert) eine Zeile ein.</summary>
    function Insert(const ALines: TArray<string>; ALine: Integer; ADirection: TAtlasNewLineDirection;
      const AOptions: TAtlasNewLineOptions): TAtlasNewLineResult;
  end;

implementation

class function TAtlasNewLineOptions.Defaults: TAtlasNewLineOptions;
begin
  Result.IndentWidth := 2;
  Result.StatementAware := True;
  Result.ContinueComments := True;
  Result.Comments := TAtlasCommentOptions.Defaults;
end;

end.
