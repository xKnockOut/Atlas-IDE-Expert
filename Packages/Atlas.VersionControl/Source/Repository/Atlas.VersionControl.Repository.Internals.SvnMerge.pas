/// <summary>Findet zu einer Zeile, die ein Merge unter SVN geändert hat, die Revision im Branch (#2588).</summary>
/// <remarks>
/// „svn blame -g“ taugt dafür nicht: Steht svn:mergeinfo an einem Ordner über der Datei oder hat sich die Datei zwischen
/// Branch und Merge auch auf trunk geändert, nennt es den Merge selbst oder die falsche Revision. Hier zählt, was der
/// Merge laut „svn log -g“ übernommen hat: Sources nennt dieselbe Datei in den Branches, LineRevision vergleicht dort den
/// Text der Zeile mit der Zeilenherkunft.
/// Nicht gefunden wird eine Datei, die im Branch anders hieß. Steht der Text dort in mehreren übernommenen Revisionen
/// (etwa „end;“), gibt es keine Antwort statt einer geratenen.</remarks>
unit Atlas.VersionControl.Repository.Internals.SvnMerge;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Internals.SvnParser;

type
  /// <summary>Datei in einem Branch, aus dem ein Merge übernommen hat.</summary>
  TAtlasSvnMergeSource = record
    /// <summary>Pfad im Repository ("/branches/x/src/A.pas").</summary>
    Path: string;
    /// <summary>Letzte übernommene Revision, die die Datei geändert hat.</summary>
    Revision: Integer;
  end;

  /// <summary>Zuordnung einer Zeile zu den übernommenen Revisionen eines Merges.</summary>
  TAtlasSvnMergeTrace = class
  public
    /// <summary>Dieselbe Datei wie APath ("/trunk/src/A.pas") in den Branches, aus denen ALog übernommen hat, in der
    /// Reihenfolge von ALog.</summary>
    class function Sources(const ALog: TAtlasSvnMergeLog; const APath: string): TArray<TAtlasSvnMergeSource>; static;
    /// <summary>Index in ALog.Merged der Revision, aus der die Zeile AText im Branch stammt; -1, wenn sie dort nicht oder
    /// in mehreren übernommenen Revisionen vorkommt. ALines ist die Datei im Branch, ABlame ihre Zeilenherkunft.
    /// </summary>
    class function LineRevision(const ALog: TAtlasSvnMergeLog; const AText: string; const ALines: TArray<string>;
      const ABlame: TArray<TAtlasVcsBlameLine>): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

/// <summary>Zeichen für Zeichen vergleichen: Pfade im Repository unterscheiden Groß- und Kleinschreibung.</summary>
function IsBelow(const APath, AFolder: string): Boolean;
begin
  Result := APath.StartsWith(AFolder.TrimRight(['/']) + '/');
end;

/// <summary>Pfad von APath hinter jedem Ziel aus ATargets, das darüber liegt, mit "/" vorn; der längste zuerst, weil er
/// die Datei am genauesten beschreibt.</summary>
function Tails(const ATargets: TArray<string>; const APath: string): TArray<string>;
var
  mTarget: string;
begin
  Result := nil;
  for mTarget in ATargets do
  begin
    if IsBelow(APath, mTarget) then
    begin
      Result := Result + [APath.Substring(mTarget.TrimRight(['/']).Length)];
    end;
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := ARight.Length - ALeft.Length;
    end));
end;

/// <summary>Dateien aus ALog, deren Pfad auf ATail endet, ohne APath selbst (Abgleich mit trunk im Branch).</summary>
function SourcesAt(const ALog: TAtlasSvnMergeLog; const APath, ATail: string): TArray<TAtlasSvnMergeSource>;
var
  mItem: TAtlasSvnMerged;
  mFile: string;
  mKnown: TDictionary<string, Integer>;
  mSource: TAtlasSvnMergeSource;
  mIndex: Integer;
begin
  Result := nil;
  mKnown := TDictionary<string, Integer>.Create;
  try
    for mItem in ALog.Merged do
    begin
      mSource.Revision := StrToIntDef(mItem.Commit.Revision, 0);
      for mFile in mItem.Files do
      begin
        if not mFile.EndsWith(ATail) or (mFile = APath) then
        begin
          Continue;
        end;
        if not mKnown.TryGetValue(mFile, mIndex) then
        begin
          mIndex := Length(Result);
          mKnown.Add(mFile, mIndex);
          mSource.Path := mFile;
          Result := Result + [mSource];
        end;
        if Result[mIndex].Revision < mSource.Revision then
        begin
          Result[mIndex].Revision := mSource.Revision;
        end;
      end;
    end;
  finally
    mKnown.Free;
  end;
end;

{ TAtlasSvnMergeTrace }

class function TAtlasSvnMergeTrace.Sources(const ALog: TAtlasSvnMergeLog;
  const APath: string): TArray<TAtlasSvnMergeSource>;
var
  mTail: string;
begin
  Result := nil;
  for mTail in Tails(ALog.Targets, APath) do
  begin
    Result := SourcesAt(ALog, APath, mTail);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
end;

class function TAtlasSvnMergeTrace.LineRevision(const ALog: TAtlasSvnMergeLog; const AText: string;
  const ALines: TArray<string>; const ABlame: TArray<TAtlasVcsBlameLine>): Integer;
var
  mMerged: TDictionary<string, Integer>;
  mIndex, mFound: Integer;
begin
  Result := -1;
  mMerged := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(ALog.Merged) do
    begin
      mMerged.AddOrSetValue(ALog.Merged[mIndex].Commit.Revision, mIndex);
    end;
    for mIndex := 0 to High(ABlame) do
    begin
      if (mIndex > High(ALines)) or (ALines[mIndex] <> AText) or
        not mMerged.TryGetValue(ABlame[mIndex].Revision, mFound) or (mFound = Result) then
      begin
        Continue;
      end;
      if Result >= 0 then
      begin
        Exit(-1);
      end;
      Result := mFound;
    end;
  finally
    mMerged.Free;
  end;
end;

end.
