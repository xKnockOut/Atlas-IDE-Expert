/// <summary>Vertrag von „Anweisung vervollständigen“: Einstellungen, Änderung und Rechnungen für den
/// Editorteil.</summary>
/// <remarks>
/// Vertrag von „Anweisung vervollständigen“ (#697): die Typen und Rechnungen, die der Editorteil
/// (Atlas.IDE.Editor.Typing.Hosting.StatementCompletion) braucht. Gerechnet wird in
/// Atlas.IDE.Editor.Typing.Internals.StatementCompletion; Atlas.IDE.Editor.Typing.Providers.StatementCompletion stellt
/// das als IAtlasStatementCompletionRules bereit.</remarks>
unit Atlas.IDE.Editor.Typing.Contract.StatementCompletion;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasBeginEndMode = (Always, MultiLine, Never);

  TAtlasTryKind = (TryFinally, TryExcept);

  TAtlasStatementFollowUp = (None, CaseBranches, MethodBody);
  {$SCOPEDENUMS OFF}

  TAtlasStatementOptions = record
    BeginEnd: TAtlasBeginEndMode;
    TryKind: TAtlasTryKind;
    /// <summary>Einrückungsweite (Blockeinzug der IDE).</summary>
    IndentWidth: Integer;
    /// <summary>Bei Methodendeklarationen im Typ den Rumpf anlegen lassen (FollowUp).</summary>
    MethodBody: Boolean;
    /// <summary>Vorgabe: BeginEnd MultiLine, try/finally, Einzug 2, Methodenrumpf anlegen.</summary>
    class function Defaults: TAtlasStatementOptions; static;
  end;

  /// <summary>Ersetzt OldCount Zeilen ab StartLine durch Lines; danach steht der Cursor in CursorLine,
  /// CursorCharacter. FollowUp: zusätzliche Code-Aktion des Servers an FollowLine, FollowCharacter (im neuen
  /// Text).</summary>
  TAtlasStatementEdit = record
    StartLine: Integer;
    OldCount: Integer;
    Lines: TArray<string>;
    CursorLine: Integer;
    CursorCharacter: Integer;
    FollowUp: TAtlasStatementFollowUp;
    FollowLine: Integer;
    FollowCharacter: Integer;
  end;

  /// <summary>Rechnungen für den Editorteil.</summary>
  IAtlasStatementCompletionRules = interface
    ['{F6363CFE-0EA9-4269-AFC9-659B7CE729B5}']
    /// <summary>Vervollständigt die Anweisung in Zeile ALine. False, wenn nichts zu tun ist (leere Zeile,
    /// Kommentar).</summary>
    function Complete(const AText: string; ALine: Integer; const AOptions: TAtlasStatementOptions;
      out AEdit: TAtlasStatementEdit): Boolean;
    /// <summary>Steht in ALine ein try ohne finally/except/end? Dann fragt die IDE bei tryKind "ask".</summary>
    function NeedsTryKind(const AText: string; ALine: Integer): Boolean;
    /// <summary>AEdit auf ALines angewandt.</summary>
    function Apply(const ALines: TArray<string>; const AEdit: TAtlasStatementEdit): TArray<string>;
    /// <summary>Nach den case-Zweigen des Servers: Folgt auf die leere Cursorzeile ACursorLine ein neuer Zweig
    /// ("alLeft: ;"), fällt sie weg und der Cursor steht vor dem ";" des ersten Zweigs. False ohne Zweige.
    /// </summary>
    function AfterCaseBranches(var ALines: TArray<string>; var ACursorLine, ACursorCharacter: Integer):
      Boolean;
  end;

implementation

class function TAtlasStatementOptions.Defaults: TAtlasStatementOptions;
begin
  Result.BeginEnd := TAtlasBeginEndMode.MultiLine;
  Result.TryKind := TAtlasTryKind.TryFinally;
  Result.IndentWidth := 2;
  Result.MethodBody := True;
end;

end.
