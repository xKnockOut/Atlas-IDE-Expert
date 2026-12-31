/// <summary>Was das Hosting der Änderungsmarken zum Stand der beobachteten Datei beiträgt.</summary>
/// <remarks>
/// Texte der Vergleichsbasis, Puffer und Neuzeichnen des oberen Editors sowie die ganzen Nachrichten des Trackers
/// (#1275) als TAtlasLineWatchHooks. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LineChanges.Hosting.WatchHost;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Contract.Watch;

type
  /// <summary>Haken für den Stand der beobachteten Datei.</summary>
  TAtlasLineWatchHost = class
  private
    /// <summary>Datei und Text im oberen Editor; False ohne.</summary>
    class function TopText(out AFileName, AText: string): Boolean; static;
  public
    /// <summary>Haken mit AMessage für die Meldungsansicht; ABlame liefert die Haken des Trackers und läuft erst, wenn
    /// der Stand sie braucht.</summary>
    class function Hooks(const AMessage: TProc<string>;
      const ABlame: TFunc<TAtlasBlameHooks>): TAtlasLineWatchHooks; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.VersionControl.Repository.Contract,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Texts;

{ TAtlasLineWatchHost }

class function TAtlasLineWatchHost.TopText(out AFileName, AText: string): Boolean;
var
  mView: IOTAEditView;
begin
  AFileName := '';
  AText := '';
  mView := TAtlasEditorBuffer.TopView;
  Result := (mView <> nil) and (mView.Buffer <> nil);
  if Result then
  begin
    AFileName := mView.Buffer.FileName;
    AText := TAtlasEditorBuffer.Text(mView.Buffer);
  end;
end;

class function TAtlasLineWatchHost.Hooks(const AMessage: TProc<string>;
  const ABlame: TFunc<TAtlasBlameHooks>): TAtlasLineWatchHooks;
var
  mMessage: TProc<string>;
  mBlame: TFunc<TAtlasBlameHooks>;
begin
  mMessage := AMessage;
  mBlame := ABlame;
  Result.OldTitle := TAtlasLineChangesCaptions.OldTitle;
  Result.BaseText := TAtlasLineChangesCaptions.BaseText;
  Result.BaseMissing :=
    procedure(ABase: string)
    begin
      mMessage(TAtlasVcsLineChangesTexts.Fmt(TAtlasVcsLineChangesTextId.BaseMissing, [ABase]));
    end;
  Result.Repaint :=
    procedure
    begin
      TAtlasIdeEditorRefresh.RepaintTop;
    end;
  Result.TopText := TopText;
  Result.Wanted :=
    function: Boolean
    var
      mHooks: TAtlasBlameHooks;
    begin
      mHooks := mBlame();
      Result := Assigned(mHooks.Wanted) and Assigned(mHooks.Messages) and mHooks.Wanted();
    end;
  Result.Loader :=
    function: TAtlasLineMessagesFunc
    var
      mHook: TAtlasBlameMessagesHook;
    begin
      // Im Hauptthread festhalten; der Lader läuft im Hintergrund.
      mHook := mBlame().Messages;
      Result :=
        function(const AVcs: IAtlasVersionControl; const AFileName: string;
          const ALines: TArray<TAtlasVcsBlameLine>): TArray<TAtlasVcsRevisionMessage>
        begin
          Result := nil;
          if Assigned(mHook) then
          begin
            Result := mHook(AVcs, AFileName, ALines);
          end;
        end;
    end;
end;

end.
