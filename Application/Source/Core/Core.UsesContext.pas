/// <summary>Umfeld der uses-Liste einer Datei: Reihenfolge, Gruppen, Fundorte und Units zu einem Bezeichner.</summary>
/// <remarks>
/// Host-Rolle Core: Umfeld für „uses aufräumen“, „Unit einbinden“ und die Diagnosen zu ungenutzten uses (#621, #1925).
/// uses nach Herkunft gliedern (#2794): Die Gruppe einer Unit folgt aus ihrer Datei im Index und deren Fundort
/// (UnitFileOf). Namen, die der Index nicht kennt, sucht Suggesting im Namensindex der Bibliothek (#4020).</remarks>
unit Core.UsesContext;

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Atlas.Common.Semantics.Contract,
  Core.Workspace.Registry;

type
  /// <summary>Einstellungen und Namespaces des Ordners einer Datei für ihre uses-Liste.</summary>
  TCoreUsesWorkspace = record
    Sort: Boolean;
    SortByNamespace: Boolean;
    SortByOrigin: Boolean;
    GroupStyle: TUsesGroupStyle;
    /// <summary>format.maxLineLength; 0 = Vorgabe.</summary>
    MaxLineLength: Integer;
    Keep: TArray<string>;
    Namespaces: TArray<string>;
  end;

  TCoreUsesWorkspaceFunc = reference to function(const AUri: string): TCoreUsesWorkspace;
  /// <summary>Fundort der Datei AFileName einer Unit aus Sicht der Datei AUri (#2794).</summary>
  TCoreUsesUnitFileFunc = reference to function(const AUri, AFileName: string): TUsesUnitFile;
  TCoreUsesLibraryNamesFunc = reference to function(const AUri: string): TLibraryNames;

  /// <summary>Was das Umfeld der uses-Liste vom Server braucht.</summary>
  TCoreUsesContextServices = record
    Documents: IDocumentStore;
    /// <summary>Vorgabe-Kodierungen für nicht geöffnete Formulare; nil = UTF-8.</summary>
    Encodings: IFileEncodings;
    Index: ISymbolIndex;
    EnsureUnit: TEnsureUnitFunc;
    WorkspaceOf: TCoreUsesWorkspaceFunc;
    /// <summary>Fundort einer Unit-Datei; nil = Gruppe nur nach Namespace.</summary>
    UnitFileOf: TCoreUsesUnitFileFunc;
    /// <summary>Namensindex der Bibliothek; nil = nur der Index.</summary>
    LibraryNamesFor: TCoreUsesLibraryNamesFunc;
    /// <summary>Findet der Compiler eine Unit der Bibliothek (#4338)? nil = jede.</summary>
    UnitUsableFor: TUnitUsableForFunc;
  end;

  /// <summary>Umfeld der uses-Liste je Datei.</summary>
  TCoreUsesContext = class
  private
    FServices: TCoreUsesContextServices;
    /// <summary>Gruppe einer Unit nach ihrer Herkunft für die Datei AUri; ohne Index nach dem Namen.</summary>
    function GroupOf(const AUri: string): TUsesGroupFunc;
    /// <summary>Namen der Module und Klassen der Formulardatei zur Unit AUri.</summary>
    procedure FormNamesOf(const AUri: string; out AModules, AClasses: TArray<string>);
  public
    /// <summary>Umfeld mit den Diensten AServices.</summary>
    constructor Create(const AServices: TCoreUsesContextServices);
    /// <summary>Sortierung und Gliederung der uses-Liste für die Datei AUri.</summary>
    function OrderOf(const AUri: string): TUsesRewrite;
    /// <summary>Index und Einstellungen für die uses-Aktionen und die Diagnosen zu ungenutzten uses (#621).
    /// </summary>
    function ContextOf(const AUri: string; out AContext: TUsesContext): Boolean;
    /// <summary>Fundort einer Unit-Datei aus Sicht von AUri (#2794): eigenes Projekt samt Suchpfad, ein anderes
    /// Projekt der Gruppe, die Delphi-Installation oder sonst der Bibliothekspfad.</summary>
    class function UnitFileFunc(AWorkspaces: TCoreWorkspaceRegistry): TCoreUsesUnitFileFunc; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Dfm.FormModel,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Index.LibraryNames,
  Atlas.Common.Index.UnitFrameworks,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesGroups,
  Atlas.Common.Semantics.UsesActions,
  Atlas.Common.Semantics.UsesUsage,
  Core.Bootstrap,
  Core.Workspace;

/// <summary>Units, die AName im interface auf oberster Ebene deklarieren.</summary>
function DeclaringFunc(const AIndex: ISymbolIndex): TUnitsDeclaringFunc;
begin
  Result :=
    function(const AName: string): TArray<string>
    var
      mLocation: TSymbolLocation;
    begin
      Result := nil;
      for mLocation in AIndex.FindSymbols(AName) do
      begin
        if mLocation.Symbol.InInterface and (mLocation.Symbol.Container = '') and
          (IndexText(mLocation.UnitName, Result) < 0) then
        begin
          Result := Result + [mLocation.UnitName];
        end;
      end;
    end;
end;

/// <summary>AServices.UnitUsableFor für AUri; nil ohne.</summary>
function UsableOf(const AServices: TCoreUsesContextServices; const AUri: string): TUnitUsableFunc;
begin
  Result := nil;
  if Assigned(AServices.UnitUsableFor) then
  begin
    Result := AServices.UnitUsableFor(AUri);
  end;
end;

/// <summary>Die Units aus AUnits, die der Compiler findet; im Index AServices.Index stehen auch Bibliotheks-Units,
/// deren Quelltext nur im Browsing-Pfad liegt. Projekt-Units bleiben immer.</summary>
function UsableUnits(const AServices: TCoreUsesContextServices; const AUri: string; const AUnits: TArray<string>):
  TArray<string>;
var
  mUsable: TUnitUsableFunc;
  mUnit: TUnitIndex;
  mUnitName: string;
begin
  Result := AUnits;
  mUsable := nil;
  if AUnits <> nil then
  begin
    mUsable := UsableOf(AServices, AUri);
  end;
  if not Assigned(mUsable) then
  begin
    Exit;
  end;
  Result := nil;
  for mUnitName in AUnits do
  begin
    if not AServices.Index.FindUnit(mUnitName, mUnit) or not mUnit.Library_ or mUsable(mUnitName) then
    begin
      Result := Result + [mUnitName];
    end;
  end;
end;

/// <summary>Units, die AName laut Namensindex der Bibliothek deklarieren und zum Framework der Datei AUri passen,
/// höchstens cMaxLibraryUnits.</summary>
function LibraryUnitsOf(const AServices: TCoreUsesContextServices; const AUri, AName: string): TArray<string>;
const
  cMaxLibraryUnits = 10;
var
  mUnits, mUsed: TArray<string>;
  mDocument: ITextDocument;
  mFramework: TUnitFramework;
  mUsable: TUnitUsableFunc;
  mUnitName: string;
begin
  Result := nil;
  if not Assigned(AServices.LibraryNamesFor) then
  begin
    Exit;
  end;
  mUnits := TLibraryNameIndex.UnitsDeclaring(AServices.LibraryNamesFor(AUri), AName);
  if mUnits = nil then
  begin
    Exit;
  end;
  mUsed := nil;
  if (AServices.Documents <> nil) and AServices.Documents.TryGet(AUri, mDocument) then
  begin
    mUsed := TPascalUses.UsedUnitsOf(mDocument.Text);
  end;
  mFramework := TUnitFrameworks.OfProject(mUsed, AServices.Index);
  mUsable := UsableOf(AServices, AUri);
  for mUnitName in mUnits do
  begin
    if (Length(Result) < cMaxLibraryUnits) and TUnitFrameworks.Fits(mUnitName, mFramework) and
      (not Assigned(mUsable) or mUsable(mUnitName)) then
    begin
      Result := Result + [mUnitName];
    end;
  end;
end;

/// <summary>Kennt AIndex ein Mitglied namens AName? Dann steht der Name im Text meist für dieses und nicht für eine
/// Routine aus einer nicht eingebundenen Unit.</summary>
function IsMemberName(const AIndex: ISymbolIndex; const AName: string): Boolean;
var
  mLocation: TSymbolLocation;
begin
  for mLocation in AIndex.FindSymbols(AName) do
  begin
    if mLocation.Symbol.Container <> '' then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Wie ADeclaring ohne Units, die der Compiler nicht findet; Namen, die der Index nicht kennt, sucht sie im
/// Namensindex der Bibliothek.</summary>
function SuggestingFunc(const AServices: TCoreUsesContextServices; const AUri: string;
  const ADeclaring: TUnitsDeclaringFunc): TUnitsDeclaringFunc;
var
  mServices: TCoreUsesContextServices;
begin
  mServices := AServices;
  Result :=
    function(const AName: string): TArray<string>
    begin
      Result := UsableUnits(mServices, AUri, ADeclaring(AName));
      if (Result = nil) and not IsMemberName(mServices.Index, AName) then
      begin
        Result := LibraryUnitsOf(mServices, AUri, AName);
      end;
    end;
end;

{ TCoreUsesContext }

constructor TCoreUsesContext.Create(const AServices: TCoreUsesContextServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TCoreUsesContext.OrderOf(const AUri: string): TUsesRewrite;
var
  mWorkspace: TCoreUsesWorkspace;
begin
  mWorkspace := FServices.WorkspaceOf(AUri);
  Result := Default(TUsesRewrite);
  Result.Sort := mWorkspace.Sort;
  Result.ByNamespace := mWorkspace.SortByNamespace;
  if mWorkspace.Sort and (FServices.Index <> nil) then
  begin
    // Gleichnamige Deklarationen: Sortieren ändert nicht, aus welcher Unit ein Bezeichner kommt (#3445).
    Result.DeclaredOf := TUsesActions.DeclaredNames(TUsesUsage.UnitInfo(FServices.Index, FServices.EnsureUnit, nil),
      mWorkspace.Namespaces);
  end;
  if mWorkspace.Sort and mWorkspace.SortByOrigin then
  begin
    Result.GroupOf := GroupOf(AUri);
    Result.GroupStyle := mWorkspace.GroupStyle;
    Result.MaxLineLength := mWorkspace.MaxLineLength;
  end;
end;

/// <summary>Unit AUnitName im Index, auch über die Unit-Namespaces (SysUtils als System.SysUtils).</summary>
function FindIndexedUnit(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; const AUnitName: string;
  out AUnit: TUnitIndex): Boolean;
var
  mNamespace: string;
begin
  Result := AIndex.FindUnit(AUnitName, AUnit);
  for mNamespace in ANamespaces do
  begin
    if Result then
    begin
      Exit;
    end;
    Result := AIndex.FindUnit(mNamespace + '.' + AUnitName, AUnit);
  end;
end;

/// <summary>Gruppe nach Fundort der Datei im Index (#2794), ohne Treffer nach Namespace.</summary>
function IndexGroupFunc(const AIndex: ISymbolIndex; const ANamespaces: TArray<string>; const AUri: string;
  const AFileOf: TCoreUsesUnitFileFunc): TUsesGroupFunc;
begin
  Result :=
    function(const AUnitName: string): TUsesGroup
    var
      mUnit: TUnitIndex;
    begin
      if FindIndexedUnit(AIndex, ANamespaces, AUnitName, mUnit) then
      begin
        Result := TUsesGroups.OfFile(mUnit.UnitName, AFileOf(AUri, mUnit.FileName));
      end
      else
      begin
        Result := TUsesGroups.OfName(AUnitName);
      end;
    end;
end;

function TCoreUsesContext.GroupOf(const AUri: string): TUsesGroupFunc;
begin
  if (FServices.Index = nil) or not Assigned(FServices.UnitFileOf) then
  begin
    Result :=
      function(const AUnitName: string): TUsesGroup
      begin
        Result := TUsesGroups.OfName(AUnitName);
      end;
    Exit;
  end;
  Result := IndexGroupFunc(FServices.Index, FServices.WorkspaceOf(AUri).Namespaces, AUri, FServices.UnitFileOf);
end;

procedure TCoreUsesContext.FormNamesOf(const AUri: string; out AModules, AClasses: TArray<string>);
var
  mFileName, mText: string;
begin
  AModules := nil;
  AClasses := nil;
  mFileName := TDocumentUris.ToPath(AUri);
  if not SameText(ExtractFileExt(mFileName), '.pas') then
  begin
    Exit;
  end;
  // Verweise der Formulardatei auf andere Module halten deren uses-Eintrag (dfm-reference-unit-missing),
  // ebenso die Klassen ihrer Komponenten (Felder im interface-Teil).
  // Offene Dokumente zuerst: Der Designer schickt den ungespeicherten Stand der Formulardatei (#402).
  if TCoreBootstrap.ReadSourceText(FServices.Documents, ChangeFileExt(mFileName, '.dfm'), FServices.Encodings,
    mText) or
    TCoreBootstrap.ReadSourceText(FServices.Documents, ChangeFileExt(mFileName, '.fmx'), FServices.Encodings,
      mText) then
  begin
    TFormModel.UsesNamesOf(mText, AModules, AClasses);
  end;
end;

function TCoreUsesContext.ContextOf(const AUri: string; out AContext: TUsesContext): Boolean;
var
  mWorkspace: TCoreUsesWorkspace;
  mSource: TUsesUsageSource;
  mModules, mClasses: TArray<string>;
begin
  AContext := Default(TUsesContext);
  mWorkspace := FServices.WorkspaceOf(AUri);
  AContext.Keep := mWorkspace.Keep;
  AContext.Namespaces := mWorkspace.Namespaces;
  FormNamesOf(AUri, mModules, mClasses);
  AContext.Info := TUsesUsage.UnitInfo(FServices.Index, FServices.EnsureUnit, mModules, mClasses);
  // Namensauflösung für ungenutzte uses (#1925): dieselbe Analyse wie die Regel unused-uses.
  mSource := Default(TUsesUsageSource);
  mSource.Index := FServices.Index;
  mSource.EnsureUnit := FServices.EnsureUnit;
  mSource.Namespaces := mWorkspace.Namespaces;
  AContext.Resolve := TUsesUsage.ResolveFunc(mSource, TDocumentUris.ToPath(AUri), AContext.Info);
  AContext.ResolveTree := TUsesUsage.ResolveTreeFunc(mSource, TDocumentUris.ToPath(AUri), AContext.Info);
  AContext.Declaring := DeclaringFunc(FServices.Index);
  AContext.Suggesting := SuggestingFunc(FServices, AUri, AContext.Declaring);
  AContext.GroupOf := GroupOf(AUri);
  Result := True;
end;

class function TCoreUsesContext.UnitFileFunc(AWorkspaces: TCoreWorkspaceRegistry): TCoreUsesUnitFileFunc;
begin
  Result :=
    function(const AUri, AFileName: string): TUsesUnitFile
    var
      mOwn, mOther: TCoreWorkspace;
      mInstallPath: string;
    begin
      Result := Default(TUsesUnitFile);
      System.TMonitor.Enter(AWorkspaces.Lock);
      try
        mOwn := AWorkspaces.Pick(TDocumentUris.ToPath(AUri));
        if (mOwn = nil) or (AFileName = '') then
        begin
          Exit;
        end;
        // Die Installation zuerst: Viele Projekte haben $(BDS)\source\rtl\... im Suchpfad, dann gehörten
        // System.Classes & Co. sonst zum eigenen Projekt oder (über ein anderes Projekt) zu den Packages.
        if TUsesGroups.InstallPathOf(AFileName, mOwn.State.BdsRoot, mInstallPath) then
        begin
          Result.Origin := TUsesFileOrigin.Installation;
          Result.InstallPath := mInstallPath;
          Exit;
        end;
        if mOwn.State.ContainsFile(AFileName) then
        begin
          Result.Origin := TUsesFileOrigin.OwnProject;
          Exit;
        end;
        for mOther in AWorkspaces.Items do
        begin
          if (mOther <> mOwn) and mOther.State.ContainsFile(AFileName) then
          begin
            Result.Origin := TUsesFileOrigin.ProjectGroup;
            Exit;
          end;
        end;
        Result.Origin := TUsesFileOrigin.LibraryPath;
      finally
        System.TMonitor.Exit(AWorkspaces.Lock);
      end;
    end;
end;

end.
