/// <summary>Wohin ist die Methode einer verwaisten Notiz umgezogen? Anfrage an die Symbolsuche des Servers und Dateien
/// aus seiner Antwort.</summary>
/// <remarks>
/// „Nach … umziehen“ (#3334) sucht die Methode einer verwaisten Notiz über den Symbolindex des Servers
/// (workspace/symbol) statt in allen Dateien. Gefragt wird nach der umgebenden Klasse: Methodennamen wie Create gibt es
/// so oft, dass die gesuchte unter den höchstens 200 Treffern fehlen könnte. Eine freie Routine wird selbst gesucht.
/// Ob die Datei die Methode enthält (bei Überladungen die mit denselben Parametertypen), prüft danach der Methodenanker
/// am Text (TAtlasNoteBook.MoveTo). Ohne VCL und Open Tools API; die Anfrage stellt die Shell.</remarks>
unit Atlas.IDE.Bookmarks.Marks.NoteMoves;

interface

type
  /// <summary>Anfrage an die Symbolsuche des Servers und Dateien aus ihrer Antwort.</summary>
  TAtlasNoteMoves = class
  public const
    /// <summary>LSP-Methode der Symbolsuche.</summary>
    cRequest = 'workspace/symbol';
  public
    /// <summary>Parameter der Anfrage zur Methode AMethod („TKunde.Runde“): ihre Klasse, ohne Klasse die Routine; ''
    /// ohne Methode.</summary>
    class function RequestOf(const AMethod: string): string; static;
    /// <summary>Dateien aus der Antwort AAnswer (SymbolInformation[]), die die Klasse von AMethod bzw. die freie
    /// Routine AMethod deklarieren, jede einmal; leer bei unbrauchbarer Antwort.</summary>
    class function FilesOf(const AAnswer, AMethod: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Text.PathKeys,
  Atlas.Text.Uris;

/// <summary>Gesuchtes Symbol zu AMethod: alles vor dem letzten Punkt (Klasse), ohne Punkt die Routine selbst.
/// </summary>
function TargetOf(const AMethod: string): string;
var
  mDot: Integer;
begin
  Result := Trim(AMethod);
  mDot := Result.LastIndexOf('.');
  if mDot >= 0 then
  begin
    Result := Copy(Result, 1, mDot);
  end;
end;

/// <summary>Steht AFileName schon in AFiles?</summary>
function HasFile(const AFiles: TArray<string>; const AFileName: string): Boolean;
var
  mFileName: string;
begin
  Result := False;
  for mFileName in AFiles do
  begin
    if TPathKeys.Same(mFileName, AFileName) then
    begin
      Exit(True);
    end;
  end;
end;

{ TAtlasNoteMoves }

class function TAtlasNoteMoves.RequestOf(const AMethod: string): string;
var
  mTarget: string;
  mParams: TJSONObject;
begin
  Result := '';
  mTarget := TargetOf(AMethod);
  if mTarget = '' then
  begin
    Exit;
  end;
  mParams := TJSONObject.Create;
  // Der Server vergleicht nur den Namen des Symbols, bei verschachtelten Klassen also den innersten.
  mParams.AddPair('query', Copy(mTarget, mTarget.LastIndexOf('.') + 2, MaxInt));
  Result := TJsonBuild.TextAndFree(mParams);
end;

class function TAtlasNoteMoves.FilesOf(const AAnswer, AMethod: string): TArray<string>;
var
  mAnswer: TJSONArray;
  mItem: TJSONValue;
  mSymbol: TJSONObject;
  mTarget, mFileName: string;
begin
  Result := nil;
  mTarget := TargetOf(AMethod);
  mAnswer := TJsonRead.ParseArray(AAnswer);
  if mAnswer = nil then
  begin
    Exit;
  end;
  try
    for mItem in mAnswer do
    begin
      mSymbol := TJsonRead.AsObject(mItem);
      // Der Server schreibt das Laufwerk klein, die Anzeige zeigt es groß.
      mFileName := TTextUris.NormalizePath(TTextUris.ToPath(TJsonRead.Text(TJsonRead.Obj(mSymbol, 'location'),
        'uri')));
      // containerName ist Unit bzw. Unit und umgebende Klasse.
      if (mFileName <> '') and SameText(TJsonRead.Text(mSymbol, 'containerName') + '.' +
        TJsonRead.Text(mSymbol, 'name'), TTextUris.BaseName(mFileName) + '.' + mTarget) and
        not HasFile(Result, mFileName) then
      begin
        Result := Result + [mFileName];
      end;
    end;
  finally
    mAnswer.Free;
  end;
end;

end.
