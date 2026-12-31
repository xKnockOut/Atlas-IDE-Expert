/// <summary>Liste der Tasten der Editorbefehle als Ziel für die Gruppen der Features.</summary>
/// <remarks>
/// IAtlasEditorKeySink für die Gruppen aus IAtlasEditorKeyGroups (#2935). Die Liste gehört dem Hosting der Befehle;
/// ihre Aufrufe reicht die Shell als TAtlasEditorKeySinkHooks herein. TAtlasIdeEditorKeys lässt den Adapter bei jedem
/// Neubelegen anlegen; er lebt nur so lange.</remarks>
unit Atlas.IDE.Base.Adapters.KeySink;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Foundation.EditorKeys;

type
  /// <summary>Taste AKey für AProc unter der Sicherung AFeature aufnehmen.</summary>
  TAtlasKeyAddProc = reference to procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
    const AProc: TProc);
  /// <summary>Wie TAtlasKeyAddProc mit eigenem Vorrang.</summary>
  TAtlasKeyAddPriorityProc = reference to procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
    const AProc: TProc; APriority: Boolean);
  /// <summary>Taste AKey aufnehmen, die AAttempt sofort ausführt und bei False weitergibt; AFlag ist je nach Aufruf
  /// „Konflikte prüfen“ bzw. der eigene Vorrang.</summary>
  TAtlasKeyAddAttemptProc = reference to procedure(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
    const AAttempt: TFunc<Boolean>; AFlag: Boolean);

  /// <summary>Aufrufe der Tastenliste; alle Felder sind gesetzt.</summary>
  TAtlasEditorKeySinkHooks = record
    AddKey: TAtlasKeyAddProc;
    AddPriorityKey: TAtlasKeyAddPriorityProc;
    /// <summary>AFlag False: ohne Konfliktprüfung.</summary>
    AddAttemptKey: TAtlasKeyAddAttemptProc;
    /// <summary>AFlag: eigener Vorrang.</summary>
    AddPriorityAttemptKey: TAtlasKeyAddAttemptProc;
  end;

  TAtlasEditorKeySinkAdapter = class(TInterfacedObject, IAtlasEditorKeySink)
  private
    FHooks: TAtlasEditorKeySinkHooks;
  public
    /// <summary>Adapter, der über die Aufrufe AHooks in die Liste schreibt.</summary>
    constructor Create(const AHooks: TAtlasEditorKeySinkHooks);
    /// <inheritdoc/>
    procedure AddKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc);
    /// <inheritdoc/>
    procedure AddPriorityKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string; const AProc: TProc;
      APriority: Boolean);
    /// <inheritdoc/>
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; ACheck: Boolean); overload;
    /// <inheritdoc/>
    procedure AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>); overload;
    /// <inheritdoc/>
    procedure AddPriorityAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
      const AAttempt: TFunc<Boolean>; APriority: Boolean);
  end;

implementation

{ TAtlasEditorKeySinkAdapter }

constructor TAtlasEditorKeySinkAdapter.Create(const AHooks: TAtlasEditorKeySinkHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasEditorKeySinkAdapter.AddKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AProc: TProc);
begin
  FHooks.AddKey(AFeature, AKey, AWhat, AProc);
end;

procedure TAtlasEditorKeySinkAdapter.AddPriorityKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AProc: TProc; APriority: Boolean);
begin
  FHooks.AddPriorityKey(AFeature, AKey, AWhat, AProc, APriority);
end;

procedure TAtlasEditorKeySinkAdapter.AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AAttempt: TFunc<Boolean>; ACheck: Boolean);
begin
  FHooks.AddAttemptKey(AFeature, AKey, AWhat, AAttempt, ACheck);
end;

procedure TAtlasEditorKeySinkAdapter.AddAttemptKey(AFeature: TAtlasFeature; AKey: Integer; const AWhat: string;
  const AAttempt: TFunc<Boolean>);
begin
  FHooks.AddAttemptKey(AFeature, AKey, AWhat, AAttempt, True);
end;

procedure TAtlasEditorKeySinkAdapter.AddPriorityAttemptKey(AFeature: TAtlasFeature; AKey: Integer;
  const AWhat: string; const AAttempt: TFunc<Boolean>; APriority: Boolean);
begin
  FHooks.AddPriorityAttemptKey(AFeature, AKey, AWhat, AAttempt, APriority);
end;

end.
