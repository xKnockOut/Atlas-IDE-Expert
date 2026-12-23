/// <summary>Liest Inhalte vieler Dateien: gebündelt, wo die Versionsverwaltung das kann, sonst Datei für Datei.
/// </summary>
/// <remarks>Git liest gebündelt (IAtlasVcsContents). svn cat trennt mehrere Dateien in seiner Ausgabe nicht; SVN
/// braucht deshalb einen Aufruf je Datei.</remarks>
unit Atlas.VersionControl.Repository.Contents;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Contents;

type
  /// <summary>Inhalte vieler Dateien aus einer Arbeitskopie.</summary>
  TAtlasVcsContentReader = class
  public const
    /// <summary>So viele Dateien auf einmal, wenn gebündelt gelesen wird.</summary>
    cBatch = 500;
  public
    /// <summary>So viele Dateien soll ein Aufrufer je Read verlangen, der dazwischen etwas prüft: cBatch, wenn AVcs
    /// gebündelt liest, sonst 1.</summary>
    class function BatchSize(const AVcs: IAtlasVersionControl): Integer; static;
    /// <summary>Inhalte zu AAsks aus AVcs in derselben Reihenfolge, wie IAtlasVcsContents.Contents.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const AAsks: TArray<TAtlasVcsContentAsk>;
      AMaxBytes: Integer; out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome; static;
    /// <summary>Wie Read mit einem Aufruf je Datei. Lässt sich eine nicht lesen (Failed), gilt sie als nicht vorhanden;
    /// jedes andere Ergebnis (Zeitlimit, Abbruch, Programm fehlt) beendet das Lesen.</summary>
    class function ReadEach(const AVcs: IAtlasVersionControl; const AAsks: TArray<TAtlasVcsContentAsk>;
      AMaxBytes: Integer; out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract.Staging;

/// <summary>Inhalt zu AAsk mit einem Aufruf.</summary>
function ReadOne(const AVcs: IAtlasVersionControl; const AAsk: TAtlasVcsContentAsk;
  out ABytes: TBytes): TAtlasVcsOutcome;
var
  mStaging: IAtlasVcsStaging;
begin
  if not AAsk.Staged then
  begin
    Result := AVcs.FileAt(AAsk.FileName, AAsk.Revision, ABytes);
  end
  else if Supports(AVcs, IAtlasVcsStaging, mStaging) then
  begin
    Result := mStaging.StagedContent(AAsk.FileName, ABytes);
  end
  else
  begin
    ABytes := nil;
    Result := TAtlasVcsOutcome.Failed;
  end;
end;

{ TAtlasVcsContentReader }

class function TAtlasVcsContentReader.BatchSize(const AVcs: IAtlasVersionControl): Integer;
begin
  Result := 1;
  if Supports(AVcs, IAtlasVcsContents) then
  begin
    Result := cBatch;
  end;
end;

class function TAtlasVcsContentReader.Read(const AVcs: IAtlasVersionControl;
  const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
  out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mContents: IAtlasVcsContents;
begin
  if Supports(AVcs, IAtlasVcsContents, mContents) then
  begin
    Result := mContents.Contents(AAsks, AMaxBytes, AContents);
  end
  else
  begin
    Result := ReadEach(AVcs, AAsks, AMaxBytes, AContents);
  end;
end;

class function TAtlasVcsContentReader.ReadEach(const AVcs: IAtlasVersionControl;
  const AAsks: TArray<TAtlasVcsContentAsk>; AMaxBytes: Integer;
  out AContents: TArray<TAtlasVcsContent>): TAtlasVcsOutcome;
var
  mIndex: Integer;
  mBytes: TBytes;
begin
  AContents := nil;
  SetLength(AContents, Length(AAsks));
  Result := TAtlasVcsOutcome.Ok;
  for mIndex := 0 to High(AAsks) do
  begin
    Result := ReadOne(AVcs, AAsks[mIndex], mBytes);
    AContents[mIndex].Found := Result = TAtlasVcsOutcome.Ok;
    AContents[mIndex].TooLarge := AContents[mIndex].Found and (Length(mBytes) > AMaxBytes);
    if AContents[mIndex].Found and not AContents[mIndex].TooLarge then
    begin
      AContents[mIndex].Bytes := mBytes;
    end;
    if not (Result in [TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Failed]) then
    begin
      Exit;
    end;
  end;
  Result := TAtlasVcsOutcome.Ok;
end;

end.
