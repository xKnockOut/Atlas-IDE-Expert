/// <summary>Inhalte vieler Dateien aus HEAD, einer Revision oder dem Index, Hilfe von
/// TAtlasGitComparisonPart.</summary>
/// <remarks>
/// Zwei Aufrufe statt einem je Datei, beide ohne Netz und mit den Namen auf stdin:
///   cat-file --batch-check       zu jedem Namen (&lt;Revision&gt;:&lt;Pfad&gt; bzw. :&lt;Pfad&gt;) Blob und Größe
///   cat-file --batch --buffer    die Inhalte dieser Blobs, je Aufruf höchstens cGroupBytes
/// Die Größe steht vor dem Inhalt: Zu große Dateien liest git gar nicht erst, und der Inhalt darf alles enthalten.
/// Heraus kommt der Blob, wie ihn auch git show nennt: Bei LFS ist das der Verweis, bei core.autocrlf der Text mit LF.
/// Submodule haben im Baum einen Commit statt eines Blobs und gelten als nicht vorhanden.
/// Ein Name endet auf stdin am Zeilenende. Dateien mit CR oder LF im Namen und alle, wenn der Prozessläufer keine
/// Eingabe kennt, liest deshalb TAtlasVcsContentReader.ReadEach.</remarks>
unit Atlas.VersionControl.Repository.Providers.Git.Internals.Contents;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Contents,
  Atlas.VersionControl.Repository.Tools;

type
  /// <summary>IAtlasVcsContents für Git ohne eigenen Zustand; die Referenzen zählt das Ganze.</summary>
  TAtlasGitContentsPart = class(TAggregatedObject, IAtlasVcsContents)
  public const
    /// <summary>So viele Bytes Inhalt höchstens je Aufruf, außer eine Datei allein ist größer.</summary>
    cGroupBytes = 16 * 1024 * 1024;
    /// <summary>Größere Dateien passen samt Kopfzeile nicht sicher in die Ausgabe eines Aufrufs (Grenze der
    /// Prozessläufer: 64 MB) und gelten immer als zu groß.</summary>
    cMaxFileBytes = 60 * 1024 * 1024;
  private
    FRoot: string;
    FCommand: TAtlasVcsCommand;
    /// <summary>Name von AAsk für cat-file; '', wenn er sich nicht auf stdin schreiben lässt.</summary>
    function NameOf(const AAsk: TAtlasVcsContentAsk): string;
    /// <summary>git cat-file mit AOptions und den Zeilen ALines auf stdin.</summary>
    function CatFile(const AOptions, ALines: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
    /// <summary>Liest die Namen ANames ohne '' nach AContents an dieselbe Stelle.</summary>
    function ReadNamed(const ANames: TArray<string>; AMaxBytes: Integer;
      var AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
    /// <summary>Liest die Dateien ohne Namen in ANames einzeln nach AContents an dieselbe Stelle.</summary>
    function ReadOthers(const AAsks: TArray<TAtlasVcsContentAsk>; const ANames: TArray<string>; AMaxBytes: Integer;
      var AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
  public
    /// <summary>Teil des Ganzen AController mit dessen Wurzel ARoot und Befehl ACommand (gehört dem Ganzen).</summary>
    constructor Create(const AController: IInterface; const ARoot: string; ACommand: TAtlasVcsCommand);
    /// <inheritdoc/>
    function Contents(const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
      out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
  end;

implementation

uses
  System.Math,
  Atlas.VersionControl.Repository.Contents,
  Atlas.VersionControl.Repository.Internals.Text;

const
  /// <summary>Ende einer Zeile von cat-file.</summary>
  cLf = 10;
  /// <summary>Felder der Antwort „Hash Art Größe“ zu einem vorhandenen Objekt.</summary>
  cInfoFields = 3;

type
  /// <summary>Ein Blob, den es zu einem Namen gibt.</summary>
  TGitBlob = record
    /// <summary>Stelle in der Liste der Namen.</summary>
    Index: Integer;
    /// <summary>Hash.</summary>
    Hash: string;
    /// <summary>Größe in Bytes.</summary>
    Size: Int64;
    /// <summary>Liest die Zeile ALine von cat-file; False, wenn sie keinen Blob nennt („… missing“, Submodul).
    /// </summary>
    function Read(const ALine: string): Boolean;
  end;

{ TGitBlob }

function TGitBlob.Read(const ALine: string): Boolean;
var
  mFields: TArray<string>;
begin
  mFields := ALine.Split([' ']);
  Result := (Length(mFields) = cInfoFields) and (mFields[1] = 'blob') and TryStrToInt64(mFields[2], Size);
  if Result then
  begin
    Hash := mFields[0];
  end;
end;

/// <summary>Zeile von AOutput ab APos ohne Zeilenende; APos steht danach hinter ihr. False am Ende.</summary>
function NextLine(const AOutput: TBytes; var APos: Integer; out ALine: string): Boolean;
var
  mEnd: Integer;
begin
  mEnd := APos;
  while (mEnd < Length(AOutput)) and (AOutput[mEnd] <> cLf) do
  begin
    Inc(mEnd);
  end;
  Result := mEnd < Length(AOutput);
  ALine := '';
  if Result then
  begin
    ALine := VcsUtf8(Copy(AOutput, APos, mEnd - APos));
    APos := mEnd + 1;
  end;
end;

/// <summary>Verteilt die Ausgabe AOutput von cat-file --batch zu den Blobs ABlobs auf AContents; False, wenn sie nicht
/// dazu passt.</summary>
function TakeContents(const AOutput: TBytes; const ABlobs: TArray<TGitBlob>;
  var AContents: TArray<TAtlasVcsContent>): Boolean;
var
  mBlob, mAnswer: TGitBlob;
  mPos: Integer;
  mLine: string;
begin
  Result := True;
  mPos := 0;
  for mBlob in ABlobs do
  begin
    mAnswer := Default(TGitBlob);
    Result := NextLine(AOutput, mPos, mLine) and mAnswer.Read(mLine) and (mAnswer.Hash = mBlob.Hash) and
      (mAnswer.Size = mBlob.Size) and (mPos + mBlob.Size < Length(AOutput));
    if not Result then
    begin
      Exit;
    end;
    AContents[mBlob.Index].Bytes := Copy(AOutput, mPos, Integer(mBlob.Size));
    // Nach jedem Inhalt folgt ein LF.
    Inc(mPos, Integer(mBlob.Size) + 1);
  end;
end;

{ TAtlasGitContentsPart }

constructor TAtlasGitContentsPart.Create(const AController: IInterface; const ARoot: string;
  ACommand: TAtlasVcsCommand);
begin
  inherited Create(AController);
  FRoot := ARoot;
  FCommand := ACommand;
end;

function TAtlasGitContentsPart.NameOf(const AAsk: TAtlasVcsContentAsk): string;
var
  mRelative, mRevision: string;
begin
  Result := '';
  if not VcsRelativePath(FRoot, AAsk.FileName, mRelative) then
  begin
    Exit;
  end;
  mRevision := Trim(AAsk.Revision);
  if AAsk.Staged then
  begin
    mRevision := '';
  end
  else if mRevision = '' then
  begin
    mRevision := 'HEAD';
  end;
  if (mRevision + mRelative).IndexOfAny([#10, #13]) < 0 then
  begin
    Result := mRevision + ':' + mRelative;
  end;
end;

function TAtlasGitContentsPart.CatFile(const AOptions, ALines: TArray<string>; out AOutput: TBytes): TAtlasVcsOutcome;
begin
  Result := FCommand.RunWithInput(['--no-optional-locks', 'cat-file'] + AOptions,
    TEncoding.UTF8.GetBytes(string.Join(#10, ALines) + #10), AOutput);
end;

/// <summary>Namen aus ANames ohne die leeren; AIndexes nennt ihre Stellen.</summary>
function Filled(const ANames: TArray<string>; out AIndexes: TArray<Integer>): TArray<string>;
var
  mIndex, mCount: Integer;
begin
  Result := nil;
  AIndexes := nil;
  SetLength(Result, Length(ANames));
  SetLength(AIndexes, Length(ANames));
  mCount := 0;
  for mIndex := 0 to High(ANames) do
  begin
    if ANames[mIndex] <> '' then
    begin
      Result[mCount] := ANames[mIndex];
      AIndexes[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
  SetLength(AIndexes, mCount);
end;

/// <summary>Vermerkt in AContents an den Stellen AIndexes, welche Blobs die Zeilen AOutput von cat-file --batch-check
/// nennen. ABlobs sind die davon, deren Inhalt höchstens AMaxBytes groß ist. False, wenn Zeilen fehlen.</summary>
function TakeInfo(const AOutput: TBytes; const AIndexes: TArray<Integer>; AMaxBytes: Integer;
  var AContents: TArray<TAtlasVcsContent>; out ABlobs: TArray<TGitBlob>): Boolean;
var
  mIndex, mPos, mCount: Integer;
  mLine: string;
  mBlob: TGitBlob;
begin
  Result := True;
  ABlobs := nil;
  SetLength(ABlobs, Length(AIndexes));
  mCount := 0;
  mPos := 0;
  for mIndex in AIndexes do
  begin
    if not NextLine(AOutput, mPos, mLine) then
    begin
      Exit(False);
    end;
    mBlob := Default(TGitBlob);
    mBlob.Index := mIndex;
    AContents[mIndex].Found := mBlob.Read(mLine);
    AContents[mIndex].TooLarge := mBlob.Size > AMaxBytes;
    // Ein leerer Blob hat nichts zu lesen.
    if (mBlob.Size > 0) and not AContents[mIndex].TooLarge then
    begin
      ABlobs[mCount] := mBlob;
      Inc(mCount);
    end;
  end;
  SetLength(ABlobs, mCount);
end;

/// <summary>Blobs aus ABlobs ab AFrom, zusammen höchstens cGroupBytes, mindestens einer; AFrom steht danach hinter
/// ihnen.</summary>
function NextGroup(const ABlobs: TArray<TGitBlob>; var AFrom: Integer): TArray<TGitBlob>;
var
  mStart: Integer;
  mBytes: Int64;
begin
  mStart := AFrom;
  mBytes := 0;
  repeat
    Inc(mBytes, ABlobs[AFrom].Size);
    Inc(AFrom);
  until (AFrom > High(ABlobs)) or (mBytes + ABlobs[AFrom].Size > TAtlasGitContentsPart.cGroupBytes);
  Result := Copy(ABlobs, mStart, AFrom - mStart);
end;

function TAtlasGitContentsPart.ReadNamed(const ANames: TArray<string>; AMaxBytes: Integer;
  var AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mNames, mHashes: TArray<string>;
  mIndexes: TArray<Integer>;
  mOutput: TBytes;
  mBlobs, mGroup: TArray<TGitBlob>;
  mFrom, mIndex: Integer;
begin
  mNames := Filled(ANames, mIndexes);
  if mNames = nil then
  begin
    Exit(TAtlasVcsOutcome.Ok);
  end;
  Result := CatFile(['--batch-check'], mNames, mOutput);
  if (Result = TAtlasVcsOutcome.Ok) and not TakeInfo(mOutput, mIndexes, Min(AMaxBytes, cMaxFileBytes), AContents,
    mBlobs) then
  begin
    Result := TAtlasVcsOutcome.Failed;
  end;
  mFrom := 0;
  while (Result = TAtlasVcsOutcome.Ok) and (mFrom < Length(mBlobs)) do
  begin
    mGroup := NextGroup(mBlobs, mFrom);
    SetLength(mHashes, Length(mGroup));
    for mIndex := 0 to High(mGroup) do
    begin
      mHashes[mIndex] := mGroup[mIndex].Hash;
    end;
    Result := CatFile(['--batch', '--buffer'], mHashes, mOutput);
    if (Result = TAtlasVcsOutcome.Ok) and not TakeContents(mOutput, mGroup, AContents) then
    begin
      Result := TAtlasVcsOutcome.Failed;
    end;
  end;
end;

function TAtlasGitContentsPart.ReadOthers(const AAsks: TArray<TAtlasVcsContentAsk>; const ANames: TArray<string>;
  AMaxBytes: Integer; var AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mAsks: TArray<TAtlasVcsContentAsk>;
  mContents: TArray<TAtlasVcsContent>;
  mIndex, mNext: Integer;
begin
  mAsks := nil;
  for mIndex := 0 to High(AAsks) do
  begin
    if ANames[mIndex] = '' then
    begin
      mAsks := mAsks + [AAsks[mIndex]];
    end;
  end;
  Result := TAtlasVcsContentReader.ReadEach(Controller as IAtlasVersionControl, mAsks, AMaxBytes, mContents);
  mNext := 0;
  for mIndex := 0 to High(AAsks) do
  begin
    if ANames[mIndex] = '' then
    begin
      AContents[mIndex] := mContents[mNext];
      Inc(mNext);
    end;
  end;
end;

function TAtlasGitContentsPart.Contents(const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
  out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  AContents := nil;
  SetLength(AContents, Length(AAsks));
  mNames := nil;
  SetLength(mNames, Length(AAsks));
  if FCommand.TakesInput then
  begin
    for mIndex := 0 to High(AAsks) do
    begin
      mNames[mIndex] := NameOf(AAsks[mIndex]);
    end;
  end;
  Result := ReadNamed(mNames, AMaxBytes, AContents);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := ReadOthers(AAsks, mNames, AMaxBytes, AContents);
  end;
end;

end.
