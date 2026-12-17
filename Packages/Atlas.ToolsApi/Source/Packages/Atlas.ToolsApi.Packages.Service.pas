/// <summary>Installierte Design-Packages und offene Formulare über die Open Tools API: auflisten, entladen, laden,
/// schließen (#534).</summary>
/// <remarks>
/// Installierte Design-Packages und offene Formulare über die Open Tools API (#534): Die Dateien der Packages in der
/// Reihenfolge der IDE, Zustand und Palette je Package, Entladen und Laden (IOTAPackageInfo.Loaded) sowie die offenen
/// Formulare mit den Klassennamen ihrer Komponenten und das Schließen eines Formulars. Nur im Hauptthread. Was zu
/// tun ist, entscheidet Atlas.IDE.Build.PackageReload.
/// - Das Package bleibt beim Entladen in der Liste der IDE (SetLoaded(False) laut ToolsAPI), ein Neustart lädt es
///   wieder.
/// - Eine Komponente wird über INTAComponent mit dem Klassennamen gelesen, sonst mit GetComponentType.</remarks>
unit Atlas.ToolsApi.Packages.Service;

interface

uses
  System.SysUtils,
  ToolsAPI;

type
  TAtlasIdeOpenForm = record
    /// <summary>Datei des Moduls des Formulars.</summary>
    ModuleFile: string;
    /// <summary>Klassennamen der Komponenten, auch der Wurzel.</summary>
    Classes: TArray<string>;
  end;

  TAtlasIdePackages = class
  public
    /// <summary>Dateien der installierten Packages, voller Pfad laut IDE, in der Reihenfolge von AIndex.</summary>
    class function Files: TArray<string>; static;
    /// <summary>Zustand und Palette des Packages an AIndex; False, wenn die IDE den Dienst nicht hat.</summary>
    class function Describe(AIndex: Integer; out ALoaded, AIdePackage: Boolean; out AComponents: TArray<string>):
      Boolean; static;
    /// <summary>Entlädt (False) oder lädt (True) das Package an AIndex; True, wenn es danach im Zustand ALoaded ist.
    /// </summary>
    class function SetLoaded(AIndex: Integer; ALoaded: Boolean): Boolean; static;
    /// <summary>Offene Formulare (Module mit Formulareditor) mit den Klassen ihrer Komponenten.</summary>
    class function OpenForms: TArray<TAtlasIdeOpenForm>; static;
    /// <summary>Schließt das Modul AModuleFile; bei Änderungen fragt die IDE. False, wenn es offen bleibt.</summary>
    class function CloseForm(const AModuleFile: string): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections;

function Services: IOTAPackageServices;
begin
  if not Supports(BorlandIDEServices, IOTAPackageServices, Result) then
  begin
    Result := nil;
  end;
end;

procedure AddClasses(const AComponent: IOTAComponent; AClasses: TList<string>);
var
  mNative: INTAComponent;
  mIndex: Integer;
begin
  if AComponent = nil then
  begin
    Exit;
  end;
  if Supports(AComponent, INTAComponent, mNative) and (mNative.GetComponent <> nil) then
  begin
    AClasses.Add(mNative.GetComponent.ClassName);
  end
  else
  begin
    AClasses.Add(AComponent.GetComponentType);
  end;
  for mIndex := 0 to AComponent.GetComponentCount - 1 do
  begin
    AddClasses(AComponent.GetComponent(mIndex), AClasses);
  end;
end;

/// <summary>Klassen des Formulars in AModule; nil ohne Formulareditor.</summary>
function FormClasses(const AModule: IOTAModule; out AFound: Boolean): TArray<string>;
var
  mIndex: Integer;
  mForm: IOTAFormEditor;
  mClasses: TList<string>;
begin
  Result := nil;
  AFound := False;
  for mIndex := 0 to AModule.ModuleFileCount - 1 do
  begin
    if Supports(AModule.ModuleFileEditors[mIndex], IOTAFormEditor, mForm) then
    begin
      AFound := True;
      mClasses := TList<string>.Create;
      try
        AddClasses(mForm.GetRootComponent, mClasses);
        Result := mClasses.ToArray;
      finally
        mClasses.Free;
      end;
      Exit;
    end;
  end;
end;

{ TAtlasIdePackages }

class function TAtlasIdePackages.Files: TArray<string>;
var
  mServices: IOTAPackageServices;
  mIndex: Integer;
begin
  Result := nil;
  mServices := Services;
  if mServices = nil then
  begin
    Exit;
  end;
  SetLength(Result, mServices.PackageCount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mServices.Package[mIndex].FileName;
  end;
end;

class function TAtlasIdePackages.Describe(AIndex: Integer; out ALoaded, AIdePackage: Boolean;
  out AComponents: TArray<string>): Boolean;
var
  mServices: IOTAPackageServices;
  mInfo: IOTAPackageInfo;
  mComponent: Integer;
begin
  ALoaded := False;
  AIdePackage := False;
  AComponents := nil;
  mServices := Services;
  Result := (mServices <> nil) and (AIndex >= 0) and (AIndex < mServices.PackageCount);
  if not Result then
  begin
    Exit;
  end;
  mInfo := mServices.Package[AIndex];
  ALoaded := mInfo.Loaded;
  AIdePackage := mInfo.IDEPackage;
  SetLength(AComponents, mServices.ComponentCount[AIndex]);
  for mComponent := 0 to High(AComponents) do
  begin
    AComponents[mComponent] := mServices.ComponentNames[AIndex, mComponent];
  end;
end;

class function TAtlasIdePackages.SetLoaded(AIndex: Integer; ALoaded: Boolean): Boolean;
var
  mServices: IOTAPackageServices;
  mInfo: IOTAPackageInfo;
begin
  mServices := Services;
  Result := (mServices <> nil) and (AIndex >= 0) and (AIndex < mServices.PackageCount);
  if not Result then
  begin
    Exit;
  end;
  mInfo := mServices.Package[AIndex];
  mInfo.Loaded := ALoaded;
  Result := mInfo.Loaded = ALoaded;
end;

class function TAtlasIdePackages.OpenForms: TArray<TAtlasIdeOpenForm>;
var
  mModules: IOTAModuleServices;
  mIndex: Integer;
  mModule: IOTAModule;
  mForm: TAtlasIdeOpenForm;
  mFound: Boolean;
begin
  Result := nil;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  for mIndex := 0 to mModules.ModuleCount - 1 do
  begin
    mModule := mModules.Modules[mIndex];
    mForm.Classes := FormClasses(mModule, mFound);
    if mFound then
    begin
      mForm.ModuleFile := mModule.FileName;
      Result := Result + [mForm];
    end;
  end;
end;

class function TAtlasIdePackages.CloseForm(const AModuleFile: string): Boolean;
var
  mModules: IOTAModuleServices;
  mModule: IOTAModule;
begin
  Result := True;
  if not Supports(BorlandIDEServices, IOTAModuleServices, mModules) then
  begin
    Exit;
  end;
  mModule := mModules.FindModule(AModuleFile);
  if mModule <> nil then
  begin
    Result := mModule.CloseModule(False);
  end;
end;

end.
