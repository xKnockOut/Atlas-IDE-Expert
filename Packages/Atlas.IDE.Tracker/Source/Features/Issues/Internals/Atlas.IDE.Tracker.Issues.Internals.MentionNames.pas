/// <summary>Anfrage atlas.server.mentionNames: Namen aus Issue-Texten den Units des Projekts zuordnen.</summary>
/// <remarks>
/// Gegenstück zu Lsp.Adapters.MentionNames im Server (#2139, dort steht das Format). Das
/// Modul kennt den Symbolindex nicht; es fragt einmal für alle Namen und baut
/// aus der Antwort den Index, gegen den Atlas.IDE.Tracker.Issues.Internals.Mentions die
/// Issues liest. Auch ein Symbol nennt die Datei seiner Unit: Ein Issue, das nur
/// die Klasse nennt, gilt sonst für jede gleichnamige Unit an anderer Stelle.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.MentionNames;

interface

uses
  Atlas.IDE.Tracker.Issues.Internals.Mentions;

type
  /// <summary>Baut die Anfrage und liest die Antwort.</summary>
  TAtlasMentionNames = class
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.mentionNames';
    /// <summary>Zeitgrenze der Anfrage; große Trackerprojekte fragen nach Tausenden Namen.</summary>
    cTimeoutMs = 30000;
  public
    /// <summary>Argumente des Befehls für ANames im Projekt AProject (Pfad der .dproj) als JSON.</summary>
    class function Arguments(const AProject: string; const ANames: TArray<string>): string; static;
    /// <summary>Nimmt Units und Symbole aus der Antwort AAnswer in AIndex auf. AComplete: Der Index des Servers war
    /// fertig; sonst später noch einmal fragen. False bei unlesbarer Antwort.</summary>
    class function Read(const AAnswer: string; AIndex: TAtlasMentionIndex; out AComplete: Boolean): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json,
  Atlas.IDE.Tracker.Issues.Contract.Mentions;

const
  /// <summary>„kind“ einer Methode in der Antwort.</summary>
  cMethodKind = 'method';

/// <summary>Nimmt den Eintrag ASymbol der Antwort in AIndex auf; ohne Namen ist er ungültig.</summary>
procedure AddSymbol(AIndex: TAtlasMentionIndex; ASymbol: TJSONObject);
var
  mName, mUnitName, mFileName, mKindName: string;
  mKind: TAtlasMentionKind;
begin
  mName := TJsonRead.Text(ASymbol, 'name');
  if mName = '' then
  begin
    Exit;
  end;
  mUnitName := TJsonRead.Text(ASymbol, 'unit');
  mFileName := TJsonRead.Text(ASymbol, 'file');
  if mFileName <> '' then
  begin
    AIndex.AddFile(mUnitName, mFileName);
  end;
  mKindName := TJsonRead.Text(ASymbol, 'kind');
  mKind := TAtlasMentionKind.ClassName;
  // Ein älterer Server nennt keine Art; ein Punkt heißt dann „TKlasse.Methode“.
  if (mKindName = cMethodKind) or ((mKindName = '') and (Pos('.', mName) > 0)) then
  begin
    mKind := TAtlasMentionKind.Method;
  end;
  AIndex.AddSymbol(mUnitName, mName, mKind);
end;

{ TAtlasMentionNames }

class function TAtlasMentionNames.Arguments(const AProject: string; const ANames: TArray<string>): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
  mOptions.AddPair('project', AProject);
  mOptions.AddPair('names', TJsonBuild.Strings(ANames));
  mArguments := TJSONArray.Create;
  mArguments.AddElement(mOptions);
  Result := TJsonBuild.TextAndFree(mArguments);
end;

class function TAtlasMentionNames.Read(const AAnswer: string; AIndex: TAtlasMentionIndex;
  out AComplete: Boolean): Boolean;
var
  mRoot, mUnit, mSymbol: TJSONObject;
begin
  AComplete := False;
  mRoot := TJsonRead.ParseObject(AAnswer);
  try
    Result := (mRoot <> nil) and (TJsonRead.Items(mRoot, 'units') <> nil);
    if not Result then
    begin
      Exit;
    end;
    AComplete := TJsonRead.Flag(mRoot, 'complete');
    for mUnit in TJsonRead.Objects(mRoot, 'units') do
    begin
      AIndex.AddUnit(TJsonRead.Text(mUnit, 'name'), TJsonRead.Text(mUnit, 'file'));
    end;
    for mSymbol in TJsonRead.Objects(mRoot, 'symbols') do
    begin
      AddSymbol(AIndex, mSymbol);
    end;
  finally
    mRoot.Free;
  end;
end;

end.
