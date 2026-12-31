/// <summary>Gemeinsame Zählung der Befehlsnutzung für die Karte „Atlas entdecken“.</summary>
/// <remarks>
/// Die Quelle der Karte (Atlas.IDE.Welcome.Adapters.Discover) bekommt Zählung, Tipps und Tasten von Base als
/// Methodenreferenzen (TAtlasIdeCommandUsage, TAtlasIdeShortcutTips). UnblockAll hebt die gesperrten Tipps auf; das
/// geht auch ohne laufende Zählung, dann über deren Dateien.</remarks>
unit Atlas.IDE.Welcome.Shell.DiscoverUsage;

interface

uses
  Atlas.IDE.Welcome.Adapters.Discover;

type
  /// <summary>Zugang der Karte „Atlas entdecken“ zur Zählung von Base.</summary>
  TAtlasWelcomeDiscoverUsage = class
  public
    /// <summary>Alle Felder für den Konstruktor von TAtlasIdeDiscover.</summary>
    class function All: TAtlasDiscoverUsage; static;
    /// <summary>Hebt alle Sperren von Tipps auf und speichert sofort; ADiscover ist die laufende Quelle der Karte, nil
    /// ohne.</summary>
    class procedure UnblockAll(ADiscover: TAtlasIdeDiscover); static;
  end;

implementation

uses
  Atlas.IDE.Base.Commands.Hosting.ShortcutTips,
  Atlas.IDE.Base.Commands.Hosting.Usage,
  Atlas.IDE.Welcome.Core.TipQueue,
  Atlas.IDE.Welcome.Page.Hosting.Discover,
  Atlas.Plugin.Commands.Tips,
  Atlas.Plugin.Commands.Usage,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasWelcomeDiscoverUsage }

class function TAtlasWelcomeDiscoverUsage.All: TAtlasDiscoverUsage;
begin
  Result := Default(TAtlasDiscoverUsage);
  Result.Usage :=
    function: TAtlasCommandUsage
    begin
      Result := nil;
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        Result := TAtlasIdeCommandUsage.Instance.Usage;
      end;
    end;
  Result.Tips :=
    function: TAtlasTips
    begin
      Result := nil;
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        Result := TAtlasIdeCommandUsage.Instance.Tips;
      end;
    end;
  Result.Folder :=
    function: string
    begin
      Result := '';
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        Result := TAtlasIdeCommandUsage.Instance.Folder;
      end;
    end;
  Result.SaveNow :=
    procedure
    begin
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        TAtlasIdeCommandUsage.Instance.SaveNow;
      end;
    end;
  Result.Changed :=
    procedure
    begin
      if TAtlasIdeCommandUsage.Instance <> nil then
      begin
        TAtlasIdeCommandUsage.Instance.Changed;
      end;
    end;
  Result.KeyOnlyText :=
    function(const AId: string; out AKeyText: string): Boolean
    begin
      Result := TAtlasIdeShortcutTips.KeyOnlyText(AId, AKeyText);
    end;
  Result.TitleText :=
    function: string
    begin
      Result := TAtlasDiscoverTexts.TitleText;
    end;
end;

class procedure TAtlasWelcomeDiscoverUsage.UnblockAll(ADiscover: TAtlasIdeDiscover);
var
  mUsage: TAtlasCommandUsage;
  mState: TAtlasDiscoverState;
begin
  if TAtlasIdeCommandUsage.Instance <> nil then
  begin
    mUsage := TAtlasIdeCommandUsage.Instance.Usage;
    mState := TAtlasDiscoverState.Parse(mUsage.Section(TAtlasDiscover.cSectionName));
    mState.Blocked := nil;
    mUsage.SetSection(TAtlasDiscover.cSectionName, mState.ToJson);
    TAtlasIdeCommandUsage.Instance.SaveNow;
    if ADiscover <> nil then
    begin
      ADiscover.Unblocked;
    end;
  end
  else
  begin
    mUsage := TAtlasCommandUsage.Create;
    try
      mUsage.LoadFromFiles(TAtlasIdeCommandUsage.TipsFile, TAtlasIdeCommandUsage.UsageFile);
      mState := TAtlasDiscoverState.Parse(mUsage.Section(TAtlasDiscover.cSectionName));
      mState.Blocked := nil;
      mUsage.SetSection(TAtlasDiscover.cSectionName, mState.ToJson);
      mUsage.SaveToFiles(TAtlasIdeCommandUsage.TipsFile, TAtlasIdeCommandUsage.UsageFile);
    finally
      mUsage.Free;
    end;
  end;
  TAtlasGuard.Log('Atlas entdecken (#757): Sperren aufgehoben');
end;

end.
