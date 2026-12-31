/// <summary>Neuladen von Design-Packages nach dem Build ohne VCL und Open Tools API: vor dem Build entladen, danach
/// wieder laden.</summary>
/// <remarks>
/// Design-Packages nach dem Build neu laden (#534), ohne VCL und ohne Open Tools API: Vor dem Build eines installierten
/// Packages entlädt der Ablauf es (Before), danach lädt er es wieder (After), auch wenn der Build scheitert, damit die
/// Palette nicht ohne das Package bleibt.
/// - Nur geladene Packages, die nicht zur IDE gehören und deren .bpl das Projekt baut; Atlas selbst nie (ein Package
///   kann sich nicht selbst neu laden): Nach einem erfolgreichen Build nennt der Ablauf einmal den Hinweis „wird nach
///   dem IDE-Neustart aktiv“.
/// - Nutzen offene Formulare Komponenten aus dem Package, fragt der Ablauf (Ask) und schließt sie nur auf ein Ja; ein
///   Nein, ein Auftrag ohne Benutzer oder ein Formular, das offen bleibt, heißt: kein Austausch, der Build läuft wie
///   bisher.
/// - Schlägt das Entladen fehl, läuft der Build ohne Austausch und der Ablauf nennt den Grund.
/// - Finish lädt, was noch entladen ist, wieder.
/// Die Texte der Meldungen reicht Hosting über NoteText herein.</remarks>
unit Atlas.IDE.Build.PackageReload.Providers.Reload;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.PackageReload.Contract;

type
  /// <summary>Der Ablauf; die Shell hält ihn als IAtlasPackageReload.</summary>
  TAtlasPackageReload = class(TInterfacedObject, IAtlasPackageReload)
  private
    FServices: TAtlasPackageReloadServices;
    FInstalled: Boolean;
    /// <summary>Dateien (wie die IDE sie nennt) der Packages, die dieser Ablauf entladen hat.</summary>
    FPending: TArray<string>;
    FAtlasNoted: Boolean;
    /// <summary>Meldet ANote mit AArgs.</summary>
    procedure Say(ANote: TAtlasPackageReloadNote; const AArgs: array of const);
    /// <summary>Stelle von AFile in FPending; -1 ohne.</summary>
    function IndexOfPending(const AFile: string): Integer;
    /// <summary>Namen der Formulare in AForms durch Komma getrennt.</summary>
    function Names(const AForms: TArray<string>): string;
    /// <summary>Schließt die Formulare in AUsing, wenn der Benutzer zustimmt; False = Package nicht austauschen (mit
    /// Meldung).</summary>
    function ClosedForms(const APackage: string; const AUsing: TArray<string>; AAsk: Boolean): Boolean;
  public
    /// <summary>Merkt die Dienste; nichts ist entladen.</summary>
    constructor Create(const AServices: TAtlasPackageReloadServices);
    /// <inheritdoc/>
    procedure Before(const AOutputFile: string; AAsk: Boolean);
    /// <inheritdoc/>
    procedure After(const AOutputFile: string; ASucceeded: Boolean);
    /// <inheritdoc/>
    procedure Finish;
    /// <inheritdoc/>
    function Unloaded: Integer;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasPackageReload }

constructor TAtlasPackageReload.Create(const AServices: TAtlasPackageReloadServices);
begin
  inherited Create;
  FServices := AServices;
  FInstalled := True;
end;

procedure TAtlasPackageReload.Say(ANote: TAtlasPackageReloadNote; const AArgs: array of const);
begin
  if Assigned(FServices.Message) then
  begin
    FServices.Message(Format(FServices.NoteText(ANote), AArgs));
  end;
end;

function TAtlasPackageReload.IndexOfPending(const AFile: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(FPending) do
  begin
    if TPathKeys.Same(FPending[mIndex], AFile) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasPackageReload.Names(const AForms: TArray<string>): string;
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
    Result := Result + FServices.Logic.NameOf(mForm);
  end;
end;

function TAtlasPackageReload.ClosedForms(const APackage: string; const AUsing: TArray<string>;
  AAsk: Boolean): Boolean;
var
  mForm: string;
begin
  Result := False;
  if not AAsk or not FServices.Ask(APackage, AUsing) then
  begin
    Say(TAtlasPackageReloadNote.SkippedForms, [APackage, Names(AUsing)]);
    Exit;
  end;
  for mForm in AUsing do
  begin
    if not FServices.CloseForm(mForm) then
    begin
      Say(TAtlasPackageReloadNote.FormNotClosed,
        [APackage, FServices.Logic.NameOf(mForm)]);
      Exit;
    end;
  end;
  Result := True;
end;

procedure TAtlasPackageReload.Finish;
var
  mFiles: TArray<string>;
  mIndex: Integer;
  mPending: string;
begin
  if FInstalled and (FPending <> nil) then
  begin
    mFiles := FServices.Files();
    for mPending in FPending do
    begin
      // Nur die Stelle in der Liste der IDE zählt; ob es Atlas ist, spielt beim Zurückladen keine Rolle.
      FServices.Logic.Skip(mPending, mFiles, mIndex);
      if mIndex >= 0 then
      begin
        FServices.SetLoaded(mIndex, True);
      end;
    end;
  end;
  FPending := nil;
  FInstalled := False;
  FServices := Default(TAtlasPackageReloadServices);
end;

procedure TAtlasPackageReload.Before(const AOutputFile: string; AAsk: Boolean);
var
  mFiles, mUsing: TArray<string>;
  mIndex: Integer;
  mInfo: TAtlasPackageReloadInfo;
  mName: string;
begin
  if not FInstalled then
  begin
    Exit;
  end;
  mFiles := FServices.Files();
  if FServices.Logic.Skip(AOutputFile, mFiles, mIndex) <> TAtlasPackageReloadSkip.None then
  begin
    Exit;
  end;
  if not FServices.Describe(mIndex, mInfo) or not mInfo.Loaded or mInfo.IdePackage then
  begin
    Exit;
  end;
  mName := FServices.Logic.NameOf(mFiles[mIndex]);
  mUsing := FServices.Logic.FormsUsing(FServices.Forms(), mInfo.Components);
  if (mUsing <> nil) and not ClosedForms(mName, mUsing, AAsk) then
  begin
    Exit;
  end;
  if FServices.SetLoaded(mIndex, False) then
  begin
    FPending := FPending + [mFiles[mIndex]];
  end
  else
  begin
    Say(TAtlasPackageReloadNote.UnloadFailed, [mName]);
  end;
end;

procedure TAtlasPackageReload.After(const AOutputFile: string; ASucceeded: Boolean);
var
  mFiles: TArray<string>;
  mIndex, mPending: Integer;
  mSkip: TAtlasPackageReloadSkip;
  mName: string;
begin
  if not FInstalled then
  begin
    Exit;
  end;
  mFiles := FServices.Files();
  mSkip := FServices.Logic.Skip(AOutputFile, mFiles, mIndex);
  if mSkip = TAtlasPackageReloadSkip.AtlasItself then
  begin
    if ASucceeded and not FAtlasNoted then
    begin
      FAtlasNoted := True;
      Say(TAtlasPackageReloadNote.AtlasNote, []);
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
  Delete(FPending, mPending, 1);
  mName := FServices.Logic.NameOf(mFiles[mIndex]);
  if not FServices.SetLoaded(mIndex, True) then
  begin
    Say(TAtlasPackageReloadNote.ReloadFailed, [mName]);
  end
  else if ASucceeded then
  begin
    Say(TAtlasPackageReloadNote.Reloaded, [mName]);
  end
  else
  begin
    Say(TAtlasPackageReloadNote.ReloadedOld, [mName]);
  end;
end;

function TAtlasPackageReload.Unloaded: Integer;
begin
  Result := Length(FPending);
end;

end.
