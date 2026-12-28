/// <summary>Neuladen von Design-Packages nach dem Build ohne VCL und Open Tools API: vor dem Build entladen, danach
/// wieder laden.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534), ohne VCL und ohne Open Tools API: Vor dem Build eines installierten
/// Packages entlädt der Dienst es (Before), danach lädt er es wieder (After), auch wenn der Build scheitert, damit die
/// Palette nicht ohne das Package bleibt.
/// - Nur geladene Packages, die nicht zur IDE gehören und deren .bpl das Projekt baut; Atlas selbst nie (ein Package
///   kann sich nicht selbst neu laden): Nach einem erfolgreichen Build nennt der Dienst einmal den Hinweis „wird nach
///   dem IDE-Neustart aktiv“.
/// - Nutzen offene Formulare Komponenten aus dem Package, fragt der Dienst (Ask) und schließt sie nur auf ein Ja; ein
///   Nein, ein Auftrag ohne Benutzer oder ein Formular, das offen bleibt, heißt: kein Austausch, der Build läuft wie
///   bisher.
/// - Schlägt das Entladen fehl, läuft der Build ohne Austausch und der Dienst nennt den Grund.
/// - Uninstall lädt, was noch entladen ist, wieder.</remarks>
unit Atlas.IDE.Build.PackageReload.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Contract;

type
  TAtlasIdePackageReload = class
  public
    /// <summary>Dienste einsetzen; nichts ist entladen.</summary>
    class procedure Install(const AServices: TAtlasPackageReloadServices); static;
    /// <summary>Wieder laden, was noch entladen ist, und die Dienste freigeben.</summary>
    class procedure Uninstall; static;
    /// <summary>Vor dem Compile von AOutputFile: bei Bedarf Formulare schließen und das Package entladen. AAsk = False
    /// bei einem Auftrag ohne Benutzer: Formulare werden nie geschlossen.</summary>
    class procedure Before(const AOutputFile: string; AAsk: Boolean); static;
    /// <summary>Nach dem Compile (oder einem Abbruch) von AOutputFile: das entladene Package wieder laden.</summary>
    class procedure After(const AOutputFile: string; ASucceeded: Boolean); static;
    /// <summary>Anzahl der Packages, die gerade entladen sind.</summary>
    class function Unloaded: Integer; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.IDE.Build.PackageReload.Hosting.Texts;

var
  GServices: TAtlasPackageReloadServices;
  GInstalled: Boolean;
  // Dateien (wie die IDE sie nennt) der Packages, die dieser Dienst entladen hat.
  GPending: TArray<string>;
  GAtlasNoted: Boolean;

procedure Say(const AText: string);
begin
  if Assigned(GServices.Message) then
  begin
    GServices.Message(AText);
  end;
end;

function IndexOfPending(const AFile: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(GPending) do
  begin
    if TPathKeys.Same(GPending[mIndex], AFile) then
    begin
      Exit(mIndex);
    end;
  end;
end;

/// <summary>Namen der Formulare in AForms durch Komma getrennt.</summary>
function Names(const AForms: TArray<string>): string;
var
  mForm: string;
begin
  Result := '';
  for mForm in AForms do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + GServices.Logic.NameOf(mForm);
  end;
end;

/// <summary>Schließt die Formulare in AUsing, wenn der Benutzer zustimmt; False = Package nicht austauschen (mit
/// Meldung).</summary>
function ClosedForms(const APackage: string; const AUsing: TArray<string>; AAsk: Boolean): Boolean;
var
  mForm: string;
begin
  Result := False;
  if not AAsk or not GServices.Ask(APackage, AUsing) then
  begin
    Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.SkippedForms, [APackage, Names(AUsing)]));
    Exit;
  end;
  for mForm in AUsing do
  begin
    if not GServices.CloseForm(mForm) then
    begin
      Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.FormNotClosed,
        [APackage, GServices.Logic.NameOf(mForm)]));
      Exit;
    end;
  end;
  Result := True;
end;

{ TAtlasIdePackageReload }

class procedure TAtlasIdePackageReload.Install(const AServices: TAtlasPackageReloadServices);
begin
  GServices := AServices;
  GInstalled := True;
  GPending := nil;
  GAtlasNoted := False;
end;

class procedure TAtlasIdePackageReload.Uninstall;
var
  mFiles: TArray<string>;
  mIndex: Integer;
  mPending: string;
begin
  if GInstalled and (GPending <> nil) then
  begin
    mFiles := GServices.Files();
    for mPending in GPending do
    begin
      // Nur die Stelle in der Liste der IDE zählt; ob es Atlas ist, spielt beim Zurückladen keine Rolle.
      GServices.Logic.Skip(mPending, mFiles, mIndex);
      if mIndex >= 0 then
      begin
        GServices.SetLoaded(mIndex, True);
      end;
    end;
  end;
  GPending := nil;
  GInstalled := False;
  GServices := Default(TAtlasPackageReloadServices);
end;

class procedure TAtlasIdePackageReload.Before(const AOutputFile: string; AAsk: Boolean);
var
  mFiles, mUsing: TArray<string>;
  mIndex: Integer;
  mInfo: TAtlasPackageReloadInfo;
  mName: string;
begin
  if not GInstalled then
  begin
    Exit;
  end;
  mFiles := GServices.Files();
  if GServices.Logic.Skip(AOutputFile, mFiles, mIndex) <> TAtlasPackageReloadSkip.None then
  begin
    Exit;
  end;
  if not GServices.Describe(mIndex, mInfo) or not mInfo.Loaded or mInfo.IdePackage then
  begin
    Exit;
  end;
  mName := GServices.Logic.NameOf(mFiles[mIndex]);
  mUsing := GServices.Logic.FormsUsing(GServices.Forms(), mInfo.Components);
  if (mUsing <> nil) and not ClosedForms(mName, mUsing, AAsk) then
  begin
    Exit;
  end;
  if GServices.SetLoaded(mIndex, False) then
  begin
    GPending := GPending + [mFiles[mIndex]];
  end
  else
  begin
    Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.UnloadFailed, [mName]));
  end;
end;

class procedure TAtlasIdePackageReload.After(const AOutputFile: string; ASucceeded: Boolean);
var
  mFiles: TArray<string>;
  mIndex, mPending: Integer;
  mSkip: TAtlasPackageReloadSkip;
  mName: string;
begin
  if not GInstalled then
  begin
    Exit;
  end;
  mFiles := GServices.Files();
  mSkip := GServices.Logic.Skip(AOutputFile, mFiles, mIndex);
  if mSkip = TAtlasPackageReloadSkip.AtlasItself then
  begin
    if ASucceeded and not GAtlasNoted then
    begin
      GAtlasNoted := True;
      Say(TAtlasPackageReloadStrings.Text(TAtlasPackageReloadTextId.AtlasNote));
    end;
    Exit;
  end;
  if mSkip <> TAtlasPackageReloadSkip.None then
  begin
    Exit;
  end;
  mPending := IndexOfPending(mFiles[mIndex]);
  if mPending < 0 then
  begin
    Exit;
  end;
  Delete(GPending, mPending, 1);
  mName := GServices.Logic.NameOf(mFiles[mIndex]);
  if not GServices.SetLoaded(mIndex, True) then
  begin
    Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.ReloadFailed, [mName]));
  end
  else if ASucceeded then
  begin
    Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.Reloaded, [mName]));
  end
  else
  begin
    Say(TAtlasPackageReloadStrings.Fmt(TAtlasPackageReloadTextId.ReloadedOld, [mName]));
  end;
end;

class function TAtlasIdePackageReload.Unloaded: Integer;
begin
  Result := Length(GPending);
end;

end.
