/// <summary>Regeln für das Neuladen installierter Design-Packages: Package-Ausgaben, bauendes Projekt, Atlas selbst und
/// betroffene Formulare.</summary>
/// <remarks>
/// Regeln für das Neuladen installierter Design-Packages (#534), ohne Open Tools API und ohne VCL: Welche Ausgabe-
/// Datei ist ein Package, welches installierte Package baut ein Projekt, ist es Atlas selbst (ein Package kann sich
/// nicht selbst neu laden) und welche offenen Formulare nutzen Komponenten daraus.</remarks>
unit Atlas.IDE.Build.PackageReload.View;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Contract;

type
  TAtlasPackageReloadView = class
  public const
    cPackageExtension = '.bpl';
    cAtlasPrefix = 'Atlas.';
  public
    /// <summary>Dateiname ohne Ordner (beide Trennzeichen).</summary>
    class function NameOf(const AFile: string): string; static;
    /// <summary>Endet die Ausgabedatei auf .bpl?</summary>
    class function IsPackage(const AOutputFile: string): Boolean; static;
    /// <summary>Stelle des installierten Packages mit dem Dateinamen von AOutputFile in AFiles; -1 ohne.</summary>
    class function FindIndex(const AFiles: TArray<string>; const AOutputFile: string): Integer; static;
    /// <summary>Warum ein Build kein Package austauscht; None mit AIndex = Stelle des Packages in AFiles.</summary>
    class function Skip(const AOutputFile: string; const AFiles: TArray<string>; out AIndex: Integer):
      TAtlasPackageReloadSkip; static;
    /// <summary>Dateien der Formulare, die eine Klasse aus AComponents nutzen (Groß- und Kleinschreibung egal), je
    /// Formular einmal, in der Reihenfolge von AForms.</summary>
    class function FormsUsing(const AForms: TArray<TAtlasPackageReloadForm>; const AComponents: TArray<string>):
      TArray<string>; static;
    /// <summary>Die Regeln als Logik für den Dienst.</summary>
    class function Logic: TAtlasPackageReloadLogic; static;
  end;

implementation

class function TAtlasPackageReloadView.NameOf(const AFile: string): string;
var
  mStart: Integer;
begin
  mStart := Length(AFile);
  while (mStart > 0) and (AFile[mStart] <> '\') and (AFile[mStart] <> '/') do
  begin
    Dec(mStart);
  end;
  Result := Copy(AFile, mStart + 1, Length(AFile));
end;

class function TAtlasPackageReloadView.IsPackage(const AOutputFile: string): Boolean;
begin
  Result := SameText(Copy(AOutputFile, Length(AOutputFile) - Length(cPackageExtension) + 1, Length(AOutputFile)),
    cPackageExtension) and (NameOf(AOutputFile) <> cPackageExtension);
end;

class function TAtlasPackageReloadView.FindIndex(const AFiles: TArray<string>; const AOutputFile: string): Integer;
var
  mIndex: Integer;
  mName: string;
begin
  Result := -1;
  mName := NameOf(AOutputFile);
  for mIndex := 0 to High(AFiles) do
  begin
    if SameText(NameOf(AFiles[mIndex]), mName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

class function TAtlasPackageReloadView.Skip(const AOutputFile: string; const AFiles: TArray<string>;
  out AIndex: Integer): TAtlasPackageReloadSkip;
begin
  AIndex := -1;
  Result := TAtlasPackageReloadSkip.NotPackage;
  if not IsPackage(AOutputFile) then
  begin
    Exit;
  end;
  AIndex := FindIndex(AFiles, AOutputFile);
  Result := TAtlasPackageReloadSkip.NotInstalled;
  if AIndex < 0 then
  begin
    Exit;
  end;
  Result := TAtlasPackageReloadSkip.None;
  if SameText(Copy(NameOf(AOutputFile), 1, Length(cAtlasPrefix)), cAtlasPrefix) then
  begin
    Result := TAtlasPackageReloadSkip.AtlasItself;
  end;
end;

class function TAtlasPackageReloadView.FormsUsing(const AForms: TArray<TAtlasPackageReloadForm>;
  const AComponents: TArray<string>): TArray<string>;
var
  mForm: TAtlasPackageReloadForm;
  mClass, mComponent: string;
  mUses: Boolean;
begin
  Result := nil;
  for mForm in AForms do
  begin
    mUses := False;
    for mClass in mForm.Classes do
    begin
      for mComponent in AComponents do
      begin
        mUses := mUses or SameText(mClass, mComponent);
      end;
    end;
    if mUses then
    begin
      Result := Result + [mForm.Name];
    end;
  end;
end;

class function TAtlasPackageReloadView.Logic: TAtlasPackageReloadLogic;
begin
  Result := Default(TAtlasPackageReloadLogic);
  Result.Skip := Skip;
  Result.FormsUsing := FormsUsing;
  Result.NameOf := NameOf;
end;

end.
