/// <summary>Benachrichtigung der Hänger-Sicherung: Eintrag in der Zentrale mit den Knöpfen der Stufe.</summary>
/// <remarks>
/// Meldet ein Urteil der Hänger-Sicherung (#4009) an die Benachrichtigungszentrale, nie als Dialog:
/// - gebremst: Warnung mit „Stapel kopieren“ und „Normaler Takt“
/// - abgeschaltet: Fehler mit „Stapel kopieren“, „Schwelle …“ und „Wieder einschalten“
/// Nur gezählte Hänger stehen im Protokoll und erscheinen hier nicht. Was die Knöpfe tun, gibt die Kompositionswurzel
/// vor. Ohne VCL.</remarks>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuardNotice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict;

type
  /// <summary>Wirkung der Knöpfe; alle laufen im Hauptthread.</summary>
  TAtlasHangGuardSteps = record
    /// <summary>Text in die Zwischenablage.</summary>
    CopyText: TProc<string>;
    /// <summary>Bremse und Zählung der Funktion zurücknehmen.</summary>
    NormalPace: TProc<TAtlasFeature>;
    /// <summary>Einstellung der Schwelle zeigen.</summary>
    ShowThreshold: TProc;
    /// <summary>Abgeschaltete Funktion wieder einschalten, Zählung von vorn.</summary>
    SwitchOn: TProc<TAtlasFeature>;
  end;

  /// <summary>Eintrag der Hänger-Sicherung in der Benachrichtigungszentrale.</summary>
  TAtlasHangGuardNotice = class
  private
    /// <summary>Knopf „Stapel kopieren“ mit den Berichten AStacks.</summary>
    class function CopyStack(const AStacks: string; const ASteps: TAtlasHangGuardSteps): TAtlasNotificationAction;
      static;
    /// <summary>Knopf ACaption, der ARun für AFeature ruft.</summary>
    class function ForFeature(const ACaption: string; AFeature: TAtlasFeature;
      const ARun: TProc<TAtlasFeature>): TAtlasNotificationAction; static;
  public
    /// <summary>Meldet AVerdict an ACenter; AThresholdMs = geltende Schwelle.</summary>
    class procedure Show(const ACenter: IAtlasNotificationCenter; const AVerdict: TAtlasHangVerdict;
      AThresholdMs: Integer; const ASteps: TAtlasHangGuardSteps); static;
  end;

implementation

uses
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardTexts,
  Atlas.IDE.Base.Core.Session.Strings;

{ TAtlasHangGuardNotice }

class function TAtlasHangGuardNotice.CopyStack(const AStacks: string;
  const ASteps: TAtlasHangGuardSteps): TAtlasNotificationAction;
var
  mStacks: string;
  mCopy: TProc<string>;
begin
  mStacks := AStacks;
  mCopy := ASteps.CopyText;
  Result.Caption := TAtlasHangGuardTexts.Caption(TAtlasHangGuardTextId.CopyStack);
  Result.Run :=
    procedure
    begin
      mCopy(mStacks);
    end;
end;

class function TAtlasHangGuardNotice.ForFeature(const ACaption: string; AFeature: TAtlasFeature;
  const ARun: TProc<TAtlasFeature>): TAtlasNotificationAction;
var
  mRun: TProc<TAtlasFeature>;
begin
  mRun := ARun;
  Result.Caption := ACaption;
  Result.Run :=
    procedure
    begin
      mRun(AFeature);
    end;
end;

class procedure TAtlasHangGuardNotice.Show(const ACenter: IAtlasNotificationCenter; const AVerdict: TAtlasHangVerdict;
  AThresholdMs: Integer; const ASteps: TAtlasHangGuardSteps);
var
  mActions: TArray<TAtlasNotificationAction>;
  mSeverity: TAtlasNotificationSeverity;
begin
  mActions := TArray<TAtlasNotificationAction>.Create(CopyStack(AVerdict.Stacks, ASteps));
  case AVerdict.Stage of
    TAtlasHangStage.Braked:
      begin
        mSeverity := TAtlasNotificationSeverity.Warning;
        mActions := mActions + [ForFeature(TAtlasHangGuardTexts.Caption(TAtlasHangGuardTextId.NormalPace),
          AVerdict.Feature, ASteps.NormalPace)];
      end;
    TAtlasHangStage.SwitchedOff:
      begin
        mSeverity := TAtlasNotificationSeverity.Error;
        mActions := mActions + [TAtlasNotificationCenter.Action(
          TAtlasHangGuardTexts.Caption(TAtlasHangGuardTextId.Threshold), ASteps.ShowThreshold),
          ForFeature(TAtlasCodeInsightStrings.Text(TAtlasCodeInsightTextId.FuseTrippedEnable), AVerdict.Feature,
          ASteps.SwitchOn)];
      end;
  else
    Exit;
  end;
  ACenter.Notify(TAtlasNotificationSources.cFuse, mSeverity, TAtlasHangGuardTexts.Title(AVerdict),
    TAtlasHangGuardTexts.Text(AVerdict, AThresholdMs), mActions);
end;

end.
