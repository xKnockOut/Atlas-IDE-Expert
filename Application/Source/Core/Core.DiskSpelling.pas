/// <summary>Schreibweise von Pfaden, wie sie auf der Platte steht.</summary>
/// <remarks>
/// Host-Rolle Core: --export-scip (#4336) schreibt Pfade, die in Git und Sourcegraph zu einer Datei passen müssen. Die
/// .dproj und {$I …} nennen Dateien unter Windows oft in anderer Groß- und Kleinschreibung. Je Ordner wird der Inhalt
/// einmal gelesen; mehrere Threads dürfen zugleich fragen.</remarks>
unit Core.DiskSpelling;

interface

uses
  System.Generics.Collections;

type
  /// <summary>Pfade unter einem Ordner mit Zwischenspeicher je Unterordner.</summary>
  TDiskSpelling = class
  private
    FRoot: string;
    /// <summary>Schützt FFolders.</summary>
    FLock: TObject;
    /// <summary>Ordner relativ zu FRoot, mit / am Ende ('' = FRoot) → Namen darin (EntriesOf).</summary>
    FFolders: TObjectDictionary<string, TDictionary<string, string>>;
    /// <summary>Namen im Ordner AFolder: jeder unter sich selbst und unter / mit seiner Großschreibung. Nur unter
    /// FLock.</summary>
    function LockedEntries(const AFolder: string): TDictionary<string, string>;
    /// <summary>AName, wie er im Ordner AFolder steht; die genaue Schreibweise geht vor, ohne Eintrag AName. Nur unter
    /// FLock.</summary>
    function LockedName(const AFolder, AName: string): string;
  public
    /// <summary>Pfade unter dem Ordner ARoot.</summary>
    constructor Create(const ARoot: string);
    destructor Destroy; override;
    /// <summary>ARelativePath (mit Schrägstrichen) in der Schreibweise der Platte; Teile, die es dort nicht gibt,
    /// bleiben, wie sie sind.</summary>
    function Spelled(const ARelativePath: string): string;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Files;

const
  /// <summary>Vor dem Schlüssel in Großschreibung; kommt in Dateinamen nicht vor.</summary>
  cUpperMark = '/';

constructor TDiskSpelling.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := IncludeTrailingPathDelimiter(ARoot);
  FLock := TObject.Create;
  FFolders := TObjectDictionary<string, TDictionary<string, string>>.Create([doOwnsValues]);
end;

destructor TDiskSpelling.Destroy;
begin
  FFolders.Free;
  FLock.Free;
  inherited;
end;

function TDiskSpelling.LockedEntries(const AFolder: string): TDictionary<string, string>;
var
  mEntry: TSearchRec;
begin
  if FFolders.TryGetValue(AFolder, Result) then
  begin
    Exit;
  end;
  Result := TDictionary<string, string>.Create;
  FFolders.Add(AFolder, Result);
  if FindFirst(FRoot + AFolder.Replace('/', PathDelim) + '*', TTextFiles.cAnyEntry, mEntry) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      Result.AddOrSetValue(mEntry.Name, mEntry.Name);
      Result.AddOrSetValue(cUpperMark + AnsiUpperCase(mEntry.Name), mEntry.Name);
    until FindNext(mEntry) <> 0;
  finally
    FindClose(mEntry);
  end;
end;

function TDiskSpelling.LockedName(const AFolder, AName: string): string;
var
  mEntries: TDictionary<string, string>;
begin
  mEntries := LockedEntries(AFolder);
  if not mEntries.TryGetValue(AName, Result) and
    not mEntries.TryGetValue(cUpperMark + AnsiUpperCase(AName), Result) then
  begin
    Result := AName;
  end;
end;

function TDiskSpelling.Spelled(const ARelativePath: string): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mParts := ARelativePath.Split(['/']);
  System.TMonitor.Enter(FLock);
  try
    for mIndex := 0 to High(mParts) do
    begin
      if mIndex > 0 then
      begin
        Result := Result + '/';
      end;
      Result := Result + LockedName(Result, mParts[mIndex]);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

end.
