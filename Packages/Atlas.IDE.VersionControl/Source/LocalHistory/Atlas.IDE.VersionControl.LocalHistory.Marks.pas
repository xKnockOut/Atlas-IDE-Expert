/// <summary>Marken des lokalen Verlaufs: welche Ereignisse eine ergeben und wie sie heißen.</summary>
/// <remarks>
/// #4005: Builds, Testläufe und Umbauten durch Atlas. Der Text einer Marke ist nur der Zusatz zu ihrer Art („Win64
/// Debug“, „2 von 312“, „Methode extrahieren“); was davor steht, zeigt das Fenster. Er bleibt in der Sprache, in der er
/// entstand. Ohne IDE und ohne Zustand außer TAtlasLocalHistoryBuilds.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Marks;

interface

uses
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Undo.Contract,
  Atlas.Plugin.LocalHistory.Contract;

type
  /// <summary>Marken zu Testläufen und Umbauten.</summary>
  TAtlasLocalHistoryMarks = class
  public
    /// <summary>Marke zu einem Testlauf: grün „312 von 312“, rot „2 von 312“ mit der Zahl der fehlgeschlagenen. False
    /// ohne auswertbare Tests.</summary>
    class function TryTests(APassed, AFailed: Integer; out AMark: TAtlasLocalHistoryMark): Boolean; static;
    /// <summary>Ist die Änderung AAction an AFiles ein Umbau und nicht nur eine Einfügehilfe? Ja bei mehreren Dateien,
    /// bei einer angelegten oder gelöschten und beim Umbenennen (Namen, die mit ARenamePrefix beginnen; '' = keine).
    /// In einer einzelnen Datei entscheiden die Stellen: mehrere, davon mindestens eine ersetzt oder gelöscht.
    /// Vergleicht die Texte, gehört also in den Hintergrund.</summary>
    class function IsRebuild(const AAction, ARenamePrefix: string; const AFiles: TArray<TAtlasFileChange>): Boolean;
      static;
    /// <summary>Marke vor dem Umbau AAction mit den Texten, die AFiles bis dahin haben.</summary>
    class function BeforeEdit(const AAction: string; const AFiles: TArray<TAtlasFileChange>): TAtlasLocalHistoryMark;
      static;
  end;

  /// <summary>Fasst die Projekte eines Compilerlaufs zu einer Marke zusammen: Die IDE meldet jedes Projekt einer
  /// Gruppe für sich.</summary>
  TAtlasLocalHistoryBuilds = record
  private
    /// <summary>Ziele der gemeldeten Projekte („Win64 Debug“), jedes einmal.</summary>
    FTargets: TArray<string>;
    /// <summary>Mindestens ein Projekt hatte Fehler.</summary>
    FFailed: Boolean;
    /// <summary>Der ganze Lauf ist vorbei: Die IDE hat das Ende der Gruppe gemeldet.</summary>
    FComplete: Boolean;
    /// <summary>Zeit der letzten Meldung; 0 = noch keine.</summary>
    FTimeUtc: TDateTime;
  public
    /// <summary>Noch kein Projekt.</summary>
    class function New: TAtlasLocalHistoryBuilds; static;
    /// <summary>Hat der Benutzer den Lauf von AProject angestoßen und dabei kompiliert oder erzeugt?</summary>
    class function IsOfUser(const AProject: TAtlasCompileProject): Boolean; static;
    /// <summary>Das Projekt AProject ist zur Zeit ATimeUtc fertig geworden.</summary>
    procedure Add(const AProject: TAtlasCompileProject; ASucceeded: Boolean; const ATimeUtc: TDateTime);
    /// <summary>Marke zum beendeten Lauf, danach beginnt der nächste. ABusy: Der Compiler läuft noch. False ohne
    /// gemeldetes Projekt und solange der Lauf dauert.</summary>
    function TryTake(ABusy: Boolean; out AMark: TAtlasLocalHistoryMark): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Arrays,
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Language;

const
  /// <summary>Zahl der Tests einer Marke: bestandene bzw. fehlgeschlagene und alle.</summary>
  cCounts: array[TAtlasLanguage] of string = ('%d von %d', '%d of %d');

/// <summary>Ändert AFile mehrere getrennte Stellen und ersetzt oder löscht dabei Zeilen? Das unterscheidet einen Umbau
/// von einer Einfügehilfe, die nur Zeilen ergänzt oder eine Stelle anpasst.</summary>
function IsScattered(const AFile: TAtlasFileChange): Boolean;
var
  mHunks: TArray<TTextLineHunk>;
  mHunk: TTextLineHunk;
begin
  Result := False;
  mHunks := TTextDiff.Hunks(TTextLines.SplitLikeStrings(AFile.Before.Text),
    TTextLines.SplitLikeStrings(AFile.After.Text));
  if Length(mHunks) < 2 then
  begin
    Exit;
  end;
  for mHunk in mHunks do
  begin
    Result := Result or (mHunk.OldCount > 0);
  end;
end;

{ TAtlasLocalHistoryMarks }

class function TAtlasLocalHistoryMarks.TryTests(APassed, AFailed: Integer; out AMark: TAtlasLocalHistoryMark): Boolean;
var
  mTotal: Integer;
begin
  AMark := Default(TAtlasLocalHistoryMark);
  mTotal := APassed + AFailed;
  Result := mTotal > 0;
  if not Result then
  begin
    Exit;
  end;
  if AFailed = 0 then
  begin
    AMark.Kind := TAtlasLocalHistoryKind.TestsGreen;
    AMark.Text := Format(cCounts[TAtlasTextLanguage.Current], [APassed, mTotal]);
  end
  else
  begin
    AMark.Kind := TAtlasLocalHistoryKind.TestsRed;
    AMark.Text := Format(cCounts[TAtlasTextLanguage.Current], [AFailed, mTotal]);
  end;
end;

class function TAtlasLocalHistoryMarks.IsRebuild(const AAction, ARenamePrefix: string;
  const AFiles: TArray<TAtlasFileChange>): Boolean;
begin
  Result := Length(AFiles) > 1;
  if not Result and (Length(AFiles) = 1) then
  begin
    Result := (AFiles[0].Kind <> TAtlasFileChangeKind.Modified) or
      ((ARenamePrefix <> '') and AAction.StartsWith(ARenamePrefix)) or IsScattered(AFiles[0]);
  end;
end;

class function TAtlasLocalHistoryMarks.BeforeEdit(const AAction: string;
  const AFiles: TArray<TAtlasFileChange>): TAtlasLocalHistoryMark;
var
  mFile: TAtlasFileChange;
  mCount: Integer;
begin
  Result := Default(TAtlasLocalHistoryMark);
  Result.Kind := TAtlasLocalHistoryKind.BeforeEdit;
  Result.Text := AAction;
  SetLength(Result.Buffers, Length(AFiles));
  mCount := 0;
  for mFile in AFiles do
  begin
    // Eine angelegte Datei gibt es vorher nicht.
    if mFile.Kind <> TAtlasFileChangeKind.Created then
    begin
      Result.Buffers[mCount].FileName := mFile.FileName;
      Result.Buffers[mCount].Text := mFile.Before.Text;
      Inc(mCount);
    end;
  end;
  SetLength(Result.Buffers, mCount);
end;

{ TAtlasLocalHistoryBuilds }

class function TAtlasLocalHistoryBuilds.New: TAtlasLocalHistoryBuilds;
begin
  Result := Default(TAtlasLocalHistoryBuilds);
end;

class function TAtlasLocalHistoryBuilds.IsOfUser(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build]);
end;

procedure TAtlasLocalHistoryBuilds.Add(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  const ATimeUtc: TDateTime);
begin
  TTextArrays.AddText(FTargets, Trim(AProject.Platform + ' ' + AProject.Configuration));
  FFailed := FFailed or not ASucceeded;
  FComplete := FComplete or (AProject.GroupDurationMs > 0);
  FTimeUtc := ATimeUtc;
end;

function TAtlasLocalHistoryBuilds.TryTake(ABusy: Boolean; out AMark: TAtlasLocalHistoryMark): Boolean;
begin
  AMark := Default(TAtlasLocalHistoryMark);
  Result := (FTimeUtc > 0) and (FComplete or not ABusy);
  if Result then
  begin
    AMark.Kind := TAtlasLocalHistoryKind.BuildOk;
    if FFailed then
    begin
      AMark.Kind := TAtlasLocalHistoryKind.BuildFailed;
    end;
    AMark.Text := string.Join(', ', FTargets);
    AMark.TimeUtc := FTimeUtc;
    Self := New;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.VersionControl.LocalHistory.Marks', [cCounts[TAtlasLanguage.German]],
    [cCounts[TAtlasLanguage.English]]);

end.
