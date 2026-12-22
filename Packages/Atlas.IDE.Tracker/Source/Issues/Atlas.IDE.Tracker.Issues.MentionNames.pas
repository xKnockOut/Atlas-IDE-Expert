/// <summary>Anfrage atlas.server.mentionNames: Namen aus Issue-Texten den Units des Projekts zuordnen.</summary>
/// <remarks>
/// Gegenstück zu Lsp.MentionNames im Server (#2139, dort steht das Format). Das
/// Modul kennt den Symbolindex nicht; es fragt einmal für alle Namen und baut
/// aus der Antwort den Index, gegen den Atlas.IDE.Tracker.Issues.Mentions die
/// Issues liest.</remarks>
unit Atlas.IDE.Tracker.Issues.MentionNames;

interface

uses
  Atlas.IDE.Tracker.Issues.Mentions;

type
  /// <summary>Baut die Anfrage und liest die Antwort.</summary>
  TAtlasMentionNames = class
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.mentionNames';
    /// <summary>Zeitgrenze der Anfrage; große Trackerprojekte fragen nach Tausenden Namen.</summary>
    cTimeoutMs = 30000;
  public
    /// <summary>Argumente des Befehls für ANames als JSON.</summary>
    class function Arguments(const ANames: TArray<string>): string; static;
    /// <summary>Nimmt Units und Symbole aus der Antwort AAnswer in AIndex auf. AComplete: Der Index des Servers war
    /// fertig; sonst später noch einmal fragen. False bei unlesbarer Antwort.</summary>
    class function Read(const AAnswer: string; AIndex: TAtlasMentionIndex; out AComplete: Boolean): Boolean; static;
  end;

implementation

uses
  System.JSON,
  Atlas.Text.Json;

{ TAtlasMentionNames }

class function TAtlasMentionNames.Arguments(const ANames: TArray<string>): string;
var
  mArguments: TJSONArray;
  mOptions: TJSONObject;
begin
  mOptions := TJSONObject.Create;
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
      if TJsonRead.Text(mSymbol, 'name') <> '' then
      begin
        AIndex.AddSymbol(TJsonRead.Text(mSymbol, 'unit'), TJsonRead.Text(mSymbol, 'name'));
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
