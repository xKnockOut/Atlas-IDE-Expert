unit Atlas.Tests.LocalHistory;

// Testhilfe zum lokalen Verlauf (#4005): baut einen Index aus wenigen Worten, für die Tests von Modell und Aufräumen.
// Zeiten sind Minuten ab cStart, Inhalte heißen mit einem Buchstaben, ein Inhalt belegt cPacked Byte.

interface

uses
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>Index im Aufbau.</summary>
  TLocalHistorySample = record
  public const
    /// <summary>Ordner des Verlaufs.</summary>
    cRoot = 'C:/Projekt';
    /// <summary>Größe jedes gepackten Inhalts.</summary>
    cPacked = 100;
  public
    /// <summary>Der Index.</summary>
    Index: TAtlasLocalHistoryIndex;
    /// <summary>Leerer Index.</summary>
    class function New: TLocalHistorySample; static;
    /// <summary>Zeit AMinute Minuten nach dem Beginn.</summary>
    class function At(AMinute: Integer): TDateTime; static;
    /// <summary>Voller Pfad der Datei AName.</summary>
    class function PathOf(const AName: string): string; static;
    /// <summary>Stelle der Datei AName in Index.Files; eine neue nimmt sie auf.</summary>
    function FileAt(const AName: string): Integer;
    /// <summary>Stand zur Minute AMinute; liefert seine Kennung.</summary>
    function Entry(AMinute: Integer; AKind: TAtlasLocalHistoryKind): Integer;
    /// <summary>Datei AName hat ab der Minute AMinute den Inhalt AHash; '' = gelöscht.</summary>
    procedure Version(const AName: string; AMinute: Integer; const AHash: string);
    /// <summary>Ausgangsstand von AName.</summary>
    procedure Baseline(const AName: string; AMinute: Integer; const AHash: string);
    /// <summary>Puffertext von AName zur Marke der Minute AMinute.</summary>
    procedure Buffer(const AName: string; AMinute: Integer; const AHash: string);
    /// <summary>Dateien von AStates als „Name=Inhalt“, sortiert und mit Komma getrennt; „?“ für unbekannt, „-“ für
    /// gelöscht, „*“ dahinter für seitdem geändert.</summary>
    class function Describe(const AStates: TArray<TAtlasLocalHistoryFileState>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils,
  Atlas.Text.Arrays,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Model;

{ TLocalHistorySample }

class function TLocalHistorySample.New: TLocalHistorySample;
begin
  Result.Index := TAtlasLocalHistoryModel.NewIndex(At(0));
end;

class function TLocalHistorySample.At(AMinute: Integer): TDateTime;
begin
  Result := TAtlasLocalHistoryModel.Normalized(IncMinute(EncodeDate(2026, 12, 1), AMinute));
end;

class function TLocalHistorySample.PathOf(const AName: string): string;
begin
  Result := (cRoot + '/' + AName).Replace('/', PathDelim);
end;

function TLocalHistorySample.FileAt(const AName: string): Integer;
begin
  Result := High(Index.Files);
  while (Result >= 0) and (Index.Files[Result].FileName <> PathOf(AName)) do
  begin
    Dec(Result);
  end;
  if Result < 0 then
  begin
    Result := TAtlasLocalHistoryModel.AddFile(Index, PathOf(AName));
  end;
end;

function TLocalHistorySample.Entry(AMinute: Integer; AKind: TAtlasLocalHistoryKind): Integer;
begin
  Result := TAtlasLocalHistoryModel.AddEntry(Index, AKind, '', At(AMinute));
end;

/// <summary>Version mit dem Inhalt AHash ab AValidFrom.</summary>
function VersionOf(const AHash: string; const AValidFrom: TDateTime): TAtlasLocalHistoryVersion;
begin
  Result := Default(TAtlasLocalHistoryVersion);
  Result.ValidFrom := AValidFrom;
  Result.Hash := AHash;
  Result.Deleted := AHash = '';
  if not Result.Deleted then
  begin
    Result.Size := 1;
    Result.PackedSize := TLocalHistorySample.cPacked;
    Result.SeenUtc := AValidFrom;
  end;
end;

procedure TLocalHistorySample.Version(const AName: string; AMinute: Integer; const AHash: string);
begin
  TAtlasLocalHistoryModel.AddVersion(Index, FileAt(AName), VersionOf(AHash, At(AMinute)));
end;

procedure TLocalHistorySample.Baseline(const AName: string; AMinute: Integer; const AHash: string);
var
  mVersion: TAtlasLocalHistoryVersion;
begin
  mVersion := VersionOf(AHash, At(AMinute));
  mVersion.Baseline := True;
  TAtlasLocalHistoryModel.AddVersion(Index, FileAt(AName), mVersion);
end;

procedure TLocalHistorySample.Buffer(const AName: string; AMinute: Integer; const AHash: string);
var
  mVersion: TAtlasLocalHistoryVersion;
begin
  mVersion := VersionOf(AHash, At(AMinute));
  mVersion.FromBuffer := True;
  mVersion.SeenUtc := 0;
  TAtlasLocalHistoryModel.AddVersion(Index, FileAt(AName), mVersion);
end;

class function TLocalHistorySample.Describe(const AStates: TArray<TAtlasLocalHistoryFileState>): string;
var
  mTexts: TArray<string>;
  mIndex: Integer;
  mText: string;
begin
  mTexts := nil;
  SetLength(mTexts, Length(AStates));
  for mIndex := 0 to High(AStates) do
  begin
    mText := AStates[mIndex].Version.Hash;
    if not AStates[mIndex].Known then
    begin
      mText := '?';
    end
    else if AStates[mIndex].Version.Deleted then
    begin
      mText := '-';
    end;
    if AStates[mIndex].ChangedSince then
    begin
      mText := mText + '*';
    end;
    mTexts[mIndex] := ExtractFileName(AStates[mIndex].FileName) + '=' + mText;
  end;
  TTextArrays.SortTexts(mTexts);
  Result := string.Join(',', mTexts);
end;

end.
