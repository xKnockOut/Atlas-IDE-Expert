/// <summary>Antwort an ein Modul, die erst später kommt; Base hält den Rückruf nur, solange dessen Scope offen
/// ist.</summary>
/// <remarks>
/// Antwort an ein Modul, die erst später kommt (#1455, Regel 3): Base hält
/// den Rückruf des Moduls nur, solange dessen Scope offen ist. Open
/// übergibt die Anmeldung dem Scope (Own); beim Abmelden des Moduls löst der
/// Scope sie und gibt den Rückruf frei, solange der Code des Moduls noch
/// geladen ist. Deliver ruft ihn danach nicht mehr. Ist der Scope schon zu,
/// ist die Anmeldung sofort gelöst. Deliver und Revoke dürfen aus
/// verschiedenen Threads kommen; der Rückruf läuft außerhalb der Sperre und
/// zählt im Hauptthread zur Zeit seines Moduls, nicht zu der von Base (#3925).
/// Nach dem Liefern ist die Anmeldung gelöst (der Scope räumt sie auf).
/// OpenCancellable hält ebenso den Abbruch-Rückruf des Moduls: Der Faden, der auf die Antwort wartet, gehört Base und
/// überlebt das Modul samt allem, was er festhält. Er fragt deshalb Cancelled und nie das Modul selbst.</remarks>
unit Atlas.IDE.Base.Core.Modules.Answer;

interface

uses
  System.SysUtils,
  System.SyncObjs,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract;

type
  /// <summary>Ausstehende Antwort; nur innerhalb von Base.</summary>
  IAtlasModuleAnswer = interface(IAtlasRegistration)
    ['{5CB6EEE2-A8B4-4234-941B-92E35AC4C162}']
    /// <summary>AText an das Modul, höchstens einmal; False, wenn das Modul abgemeldet ist oder schon geliefert
    /// wurde.</summary>
    function Deliver(const AText: string): Boolean;
    /// <summary>Wartet niemand mehr auf die Antwort? True nach dem Abmelden des Moduls oder dem Liefern, sonst sagt es
    /// der Abbruch-Rückruf des Moduls. Aus jedem Thread.</summary>
    function Cancelled: Boolean;
  end;

  TAtlasModuleAnswer = class(TAtlasRegistration, IAtlasModuleAnswer)
  private
    FDoneLock: TCriticalSection;
    FDone: TProc<string>;
    /// <summary>Abbruch-Rückruf des Moduls; darf fehlen. Nur unter FDoneLock gerufen und gelöst.</summary>
    FCancelled: TFunc<Boolean>;
  protected
    procedure DoRevoke; override;
  public
    /// <summary>Antwort mit dem Rückruf ADone.</summary>
    constructor Create(const ADone: TProc<string>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Deliver(const AText: string): Boolean;
    /// <inheritdoc/>
    function Cancelled: Boolean;
    /// <summary>Antwort für das Modul von AScope anlegen; ohne Scope oder mit geschlossenem sofort gelöst.</summary>
    class function Open(const AScope: IAtlasModuleScope; const ADone: TProc<string>): IAtlasModuleAnswer; static;
    /// <summary>Wie Open, mit dem Abbruch-Rückruf ACancelled des Moduls (nil = keiner) für Cancelled.</summary>
    class function OpenCancellable(const AScope: IAtlasModuleScope; const ADone: TProc<string>;
      const ACancelled: TFunc<Boolean>): IAtlasModuleAnswer; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract.LateCalls,
  Atlas.Plugin.Diagnostics.LateCalls,
  Atlas.Plugin.Diagnostics.ModuleTime;

{ TAtlasModuleAnswer }

constructor TAtlasModuleAnswer.Create(const ADone: TProc<string>);
begin
  inherited Create;
  FDoneLock := TCriticalSection.Create;
  FDone := ADone;
end;

destructor TAtlasModuleAnswer.Destroy;
begin
  FDoneLock.Free;
  inherited;
end;

/// <summary>Gibt die Rückrufe eines Moduls frei; damit können Objekte des Moduls enden.</summary>
procedure ReleaseCallbacks(var ADone: TProc<string>; var ACancelled: TFunc<Boolean>);
begin
  ADone := nil;
  ACancelled := nil;
end;

procedure TAtlasModuleAnswer.DoRevoke;
var
  mDone: TProc<string>;
  mCancelled: TFunc<Boolean>;
begin
  // Freigabe der Rückrufe hier, solange das Modul noch geladen ist; außerhalb der Sperre, weil damit Objekte des Moduls
  // enden können. Die Sperre wartet eine laufende Abfrage des Abbruchs ab.
  FDoneLock.Acquire;
  try
    mDone := FDone;
    FDone := nil;
    mCancelled := FCancelled;
    FCancelled := nil;
  finally
    FDoneLock.Release;
  end;
  ReleaseCallbacks(mDone, mCancelled);
end;

function TAtlasModuleAnswer.Cancelled: Boolean;
begin
  // Unter der Sperre rufen: Sonst könnte das Modul während der Abfrage entladen werden.
  FDoneLock.Acquire;
  try
    Result := IsRevoked or (Assigned(FCancelled) and FCancelled());
  finally
    FDoneLock.Release;
  end;
end;

function TAtlasModuleAnswer.Deliver(const AText: string): Boolean;
var
  mDone: TProc<string>;
  mTick: TAtlasModuleTick;
begin
  FDoneLock.Acquire;
  try
    mDone := FDone;
    FDone := nil;
  finally
    FDoneLock.Release;
  end;
  // Geliefert: Anmeldung lösen, damit der Scope sie beim nächsten Own aufräumt.
  Revoke;
  Result := Assigned(mDone);
  if Result then
  begin
    TAtlasModuleTime.Start(mDone, mTick);
    try
      TAtlasLateCalls.Note(TAtlasLateCallKind.Answer, mDone);
      mDone(AText);
    finally
      TAtlasModuleTime.Stop(mTick);
    end;
  end;
end;

class function TAtlasModuleAnswer.Open(const AScope: IAtlasModuleScope;
  const ADone: TProc<string>): IAtlasModuleAnswer;
begin
  Result := OpenCancellable(AScope, ADone, nil);
end;

class function TAtlasModuleAnswer.OpenCancellable(const AScope: IAtlasModuleScope; const ADone: TProc<string>;
  const ACancelled: TFunc<Boolean>): IAtlasModuleAnswer;
var
  mAnswer: TAtlasModuleAnswer;
begin
  mAnswer := TAtlasModuleAnswer.Create(ADone);
  Result := mAnswer;
  mAnswer.FCancelled := ACancelled;
  // Own löst sofort, wenn der Scope schon zu ist; ohne Scope gibt es niemanden, der lösen könnte.
  if AScope = nil then
  begin
    Result.Revoke;
  end
  else
  begin
    AScope.Own(Result);
  end;
end;

end.
