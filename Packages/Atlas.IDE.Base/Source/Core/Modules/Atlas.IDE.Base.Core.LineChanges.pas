/// <summary>Zugang von Base und den Modulen zu den Änderungsmarken und der Zeilenhistorie; ohne Modul ein
/// Null-Objekt.</summary>
/// <remarks>
/// Zugang von Base und den Modulen zu den Änderungsmarken und der Zeilenhistorie
/// (#507, #1905), Vertrag in Atlas.IDE.Base.Foundation.LineChanges: Das Modul
/// Versionsverwaltung meldet sein IAtlasLineChanges mit Provide über seinen Scope an;
/// ohne Modul antwortet ein Null-Objekt. Der Tracker legt seine Haken der Zeilenhistorie
/// mit ProvideBlameHooks ab. Beide lösen ihre Anmeldung beim Stoppen (Regel 3). Alle
/// Aufrufe im Hauptthread.</remarks>
unit Atlas.IDE.Base.Core.LineChanges;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.LineChanges;

type
  /// <summary>Zugang von Base und den Modulen zu den Änderungsmarken.</summary>
  TAtlasLineChangeMarks = class
  private class var
    FMarks: IAtlasLineChanges;
    FHooks: TAtlasBlameHooks;
  public
    /// <summary>Vergisst Marken und Haken beim Entladen.</summary>
    class destructor Destroy;
    /// <summary>Das Modul meldet seine Marken an; die Anmeldung gehört AScope, Lösen nimmt sie zurück.</summary>
    class function Provide(const AScope: IAtlasModuleScope; const AMarks: IAtlasLineChanges): IAtlasRegistration;
      static;
    /// <summary>Haken des Trackers ablegen; die Anmeldung gehört AScope, Lösen entfernt sie und meldet es den
    /// Marken.</summary>
    class function ProvideBlameHooks(const AScope: IAtlasModuleScope;
      const AHooks: TAtlasBlameHooks): IAtlasRegistration; static;
    /// <summary>Marken einsetzen; nil nimmt sie zurück. Module nehmen Provide.</summary>
    class procedure Bind(const AMarks: IAtlasLineChanges); static;
    /// <summary>Angemeldete Marken oder ein Null-Objekt (keine Marken, keine Wirkung).</summary>
    class function Current: IAtlasLineChanges; static;
    /// <summary>True, wenn ein Modul seine Marken angemeldet hat.</summary>
    class function Available: Boolean; static;
    /// <summary>Haken einsetzen bzw. mit Default(TAtlasBlameHooks) entfernen; meldet es den Marken. Module nehmen
    /// ProvideBlameHooks.</summary>
    class procedure SetBlameHooks(const AHooks: TAtlasBlameHooks); static;
    /// <summary>Abgelegte Haken des Trackers; leer ohne.</summary>
    class function BlameHooks: TAtlasBlameHooks; static;
  end;

  /// <summary>Antwort ohne Modul: nichts eingeschaltet, nichts zu zeigen.</summary>
  TAtlasNullLineChanges = class(TInterfacedObject, IAtlasLineChanges)
  public
    /// <inheritdoc/>
    function Enabled: Boolean;
    /// <inheritdoc/>
    procedure GoToChange(AForward: Boolean);
    /// <inheritdoc/>
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    /// <inheritdoc/>
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    /// <inheritdoc/>
    procedure RefreshBlameTip;
    /// <inheritdoc/>
    procedure HideBlameTip;
    /// <inheritdoc/>
    procedure BlameHooksChanged;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.Hook;

{ TAtlasLineChangeMarks }

class destructor TAtlasLineChangeMarks.Destroy;
begin
  FMarks := nil;
  FHooks := Default(TAtlasBlameHooks);
end;

class function TAtlasLineChangeMarks.Provide(const AScope: IAtlasModuleScope;
  const AMarks: IAtlasLineChanges): IAtlasRegistration;
begin
  Bind(AMarks);
  Result := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      Bind(nil);
    end);
end;

class function TAtlasLineChangeMarks.ProvideBlameHooks(const AScope: IAtlasModuleScope;
  const AHooks: TAtlasBlameHooks): IAtlasRegistration;
begin
  SetBlameHooks(AHooks);
  Result := TAtlasModuleHook.Own(AScope,
    procedure
    begin
      SetBlameHooks(Default(TAtlasBlameHooks));
    end);
end;

class procedure TAtlasLineChangeMarks.Bind(const AMarks: IAtlasLineChanges);
begin
  FMarks := AMarks;
end;

class function TAtlasLineChangeMarks.Current: IAtlasLineChanges;
begin
  Result := FMarks;
  if Result = nil then
  begin
    Result := TAtlasNullLineChanges.Create;
  end;
end;

class function TAtlasLineChangeMarks.Available: Boolean;
begin
  Result := FMarks <> nil;
end;

class procedure TAtlasLineChangeMarks.SetBlameHooks(const AHooks: TAtlasBlameHooks);
begin
  FHooks := AHooks;
  if FMarks <> nil then
  begin
    FMarks.BlameHooksChanged;
  end;
end;

class function TAtlasLineChangeMarks.BlameHooks: TAtlasBlameHooks;
begin
  Result := FHooks;
end;

{ TAtlasNullLineChanges }

function TAtlasNullLineChanges.Enabled: Boolean;
begin
  Result := False;
end;

procedure TAtlasNullLineChanges.GoToChange(AForward: Boolean);
begin
  // Ohne Modul keine Wirkung.
end;

function TAtlasNullLineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  AChanges := nil;
  ALineCount := 0;
  Result := False;
end;

function TAtlasNullLineChanges.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  ACommit := Default(TAtlasBlameCommit);
  Result := False;
end;

procedure TAtlasNullLineChanges.RefreshBlameTip;
begin
  // Ohne Modul kein Hover.
end;

procedure TAtlasNullLineChanges.HideBlameTip;
begin
  // Ohne Modul kein Hover.
end;

procedure TAtlasNullLineChanges.BlameHooksChanged;
begin
  // Ohne Modul liest niemand die Haken.
end;

end.
