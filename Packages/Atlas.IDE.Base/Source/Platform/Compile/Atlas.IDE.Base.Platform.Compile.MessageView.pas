/// <summary>Compilermeldungen aus dem Meldungsfenster der IDE lesen.</summary>
/// <remarks>
/// Compilermeldungen aus dem Meldungsfenster der IDE lesen (#528). Die Open
/// Tools API kann Meldungen nur hinzufügen, nicht lesen.
///
/// Weg (in RAD Studio 13 erprobt): Der Reiter „Build“ ist
/// ein selbst gezeichneter Virtual Tree (TMessageViewForm › MessageTreeView0,
/// Klasse TBetterHintWindowVirtualDrawTree) ohne Text-Eigenschaft. Über RTTI
/// sind GetFirst/GetNext/GetNodeData erreichbar; hinter den Knotendaten liegen
/// Objekte der IDE. Meldungen des Compilers sind TCompilerMsgLine-Nachfahren
/// (TToolCompilerMessageLine) mit den Eigenschaften Kind (msgError, msgWarning,
/// msgHint, msgInfo …), Message ("E2003 …"), FileName, Line und Column.
/// Ohne Zwischenablage, ohne Fenster nach vorn zu holen, im Hauptthread.
/// Ausweichwege, falls eine IDE-Version das ändert: „Alles auswählen“ +
/// „Kopieren“ über die Zwischenablage oder der Reiter
/// „Ausgabe“ bei ausführlicher Compilerausgabe. Ist der Baum nicht lesbar,
/// meldet Read das mit Grund; Atlas arbeitet dann ohne Compilermeldungen.</remarks>
unit Atlas.IDE.Base.Platform.Compile.MessageView;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Plugin.Build.Events,
  Atlas.Plugin.Build.Messages;

type
  TAtlasMessageView = class
  public
    /// <summary>Compilermeldungen des Reiters „Build“; False mit Grund in AInfo, wenn er nicht lesbar ist.</summary>
    class function Read(out AMessages: TArray<TAtlasCompilerMessage>; out AInfo: string): Boolean; static;
  end;

  /// <summary>AReadable: Der Reiter war lesbar (sonst sind AMessages leer und sagen nichts über den Lauf).</summary>
  TAtlasMessagesProc = reference to procedure(const AMessages: TArray<TAtlasCompilerMessage>;
    const AProject: TAtlasCompileProject; ASucceeded: Boolean; const AInfo: string; AReadable: Boolean);

  /// <summary>Liest nach jedem Compile den Reiter „Build“ und gibt die Meldungen weiter (#528).</summary>
  TAtlasMessageViewReader = class(TAtlasCompileParticipant)
  private
    FOnMessages: TAtlasMessagesProc;
    FPending: Boolean;
    FProject: TAtlasCompileProject;
    FSucceeded: Boolean;
    /// <summary>Merkt das Lesen nach dem Lauf vor, einmal je Lauf; ASucceeded ist das Ergebnis.</summary>
    procedure ReadSoon(ASucceeded: Boolean);
  public
    /// <summary>AOnMessages im Hauptthread, nachdem die IDE die Meldungen eingetragen hat.</summary>
    constructor Create(const AOnMessages: TAtlasMessagesProc);
    procedure ProjectStarted(const AProject: TAtlasCompileProject); override;
    procedure GroupFinished(ASucceeded: Boolean; ADurationMs: Int64); override;
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean; ADurationMs: Int64); override;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Diagnostics.Guard,
  System.Rtti,
  Vcl.Forms,
  Atlas.Vcl.Controls.VirtualTree;

const
  cFormClass = 'TMessageViewForm';
  cTreeNamePart = 'MESSAGETREEVIEW';
  cMessageLineClass = 'TCompilerMsgLine';
  cMaxNodes = 20000;
  // Diagnosetexte für das Protokoll (nicht in der Oberfläche).
  cFormMissing = '%s nicht gefunden';
  cTreeMissing = 'Meldungsbaum nicht gefunden';
  cNoRtti = '%s: über RTTI nicht erreichbar (%s)';
  cWalked = '%d Knoten, %d Meldungen';

function FindTree(AOwner: TComponent): TComponent;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to AOwner.ComponentCount - 1 do
  begin
    if Pos(cTreeNamePart, UpperCase(AOwner.Components[mIndex].Name)) > 0 then
    begin
      Exit(AOwner.Components[mIndex]);
    end;
    Result := FindTree(AOwner.Components[mIndex]);
    if Result <> nil then
    begin
      Exit;
    end;
  end;
end;

function InheritsFromName(AObject: TObject; const AClassName: string): Boolean;
var
  mClassType: TClass;
begin
  mClassType := AObject.ClassType;
  while mClassType <> nil do
  begin
    if SameText(mClassType.ClassName, AClassName) then
    begin
      Exit(True);
    end;
    mClassType := mClassType.ClassParent;
  end;
  Result := False;
end;

function PropValue(AContext: TRttiContext; AObject: TObject; const AName: string): TValue;
var
  mProp: TRttiProperty;
begin
  mProp := AContext.GetType(AObject.ClassType).GetProperty(AName);
  if (mProp = nil) or not mProp.IsReadable then
  begin
    Exit(TValue.Empty);
  end;
  Result := mProp.GetValue(AObject);
end;

function AsInt(const AValue: TValue): Integer;
begin
  if AValue.IsOrdinal then
  begin
    Result := AValue.AsOrdinal;
  end
  else
  begin
    Result := 0;
  end;
end;

{ TAtlasMessageViewReader }

constructor TAtlasMessageViewReader.Create(const AOnMessages: TAtlasMessagesProc);
begin
  inherited Create;
  FOnMessages := AOnMessages;
end;

procedure TAtlasMessageViewReader.ProjectStarted(const AProject: TAtlasCompileProject);
begin
  FProject := AProject;
end;

procedure TAtlasMessageViewReader.GroupFinished(ASucceeded: Boolean; ADurationMs: Int64);
begin
  // Dauer des ganzen Laufs für die Zusammenfassung der Projektgruppe (#758); das Lesen wartet ohnehin auf die
  // Nachrichtenschleife.
  FProject.GroupDurationMs := ADurationMs;
  ReadSoon(ASucceeded);
end;

procedure TAtlasMessageViewReader.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean;
  ADurationMs: Int64);
begin
  FProject := AProject;
  // Build-Dauer für den Projektverlauf (#758).
  FProject.DurationMs := ADurationMs;
  ReadSoon(ASucceeded);
end;

procedure TAtlasMessageViewReader.ReadSoon(ASucceeded: Boolean);
begin
  FSucceeded := ASucceeded;
  // Ein Lesen je Lauf: Gruppe und Projekte melden das Ende kurz nacheinander.
  if FPending then
  begin
    Exit;
  end;
  FPending := True;
  TAtlasMainThread.ForceQueue(TAtlasFeature.Build,
    procedure
    var
      Messages: TArray<TAtlasCompilerMessage>;
      Info: string;
      Readable: Boolean;
    begin
      FPending := False;
      Messages := nil;
      Readable := False;
      try
        Readable := TAtlasMessageView.Read(Messages, Info);
      except
        on E: Exception do
          Info := Info + '; ' + E.ClassName + ': ' + E.Message;
      end;
      if Assigned(FOnMessages) then
      begin
        FOnMessages(Messages, FProject, FSucceeded, Info, Readable);
      end;
    end);
end;

{ TAtlasMessageView }

/// <summary>Meldungsbaum des Meldungsfensters; nil mit Grund in AInfo.</summary>
function MessageTree(out AInfo: string): TComponent;
var
  mIndex: Integer;
  mForm: TForm;
begin
  Result := nil;
  mForm := nil;
  for mIndex := 0 to Screen.FormCount - 1 do
  begin
    if SameText(Screen.Forms[mIndex].ClassName, cFormClass) then
    begin
      mForm := Screen.Forms[mIndex];
    end;
  end;
  if mForm = nil then
  begin
    AInfo := Format(cFormMissing, [cFormClass]);
  end
  else
  begin
    Result := FindTree(mForm);
    if Result = nil then
    begin
      AInfo := cTreeMissing;
    end;
  end;
end;

/// <summary>Meldung aus den Daten eines Knotens; False, wenn es keine Compilermeldung ist.</summary>
function MessageOf(const AContext: TRttiContext; AData: Pointer; out AMessage: TAtlasCompilerMessage): Boolean;
var
  mLine: TObject;
begin
  mLine := nil;
  if AData <> nil then
  begin
    mLine := TAtlasVirtualTree.ObjectAt(PPointer(AData)^);
  end;
  Result := (mLine <> nil) and InheritsFromName(mLine, cMessageLineClass);
  if Result then
  begin
    AMessage := TAtlasCompilerMessages.FromIde(PropValue(AContext, mLine, 'Kind').ToString,
      PropValue(AContext, mLine, 'Message').ToString, PropValue(AContext, mLine, 'FileName').ToString,
      AsInt(PropValue(AContext, mLine, 'Line')), AsInt(PropValue(AContext, mLine, 'Column')));
  end;
end;

{ TAtlasMessageView }

class function TAtlasMessageView.Read(out AMessages: TArray<TAtlasCompilerMessage>; out AInfo: string): Boolean;
var
  mCount: Integer;
  mContext: TRttiContext;
  mTree: TComponent;
  mWalk: TAtlasVirtualTree;
  mNode: Pointer;
  mMessage: TAtlasCompilerMessage;
begin
  Result := False;
  AMessages := nil;
  mTree := MessageTree(AInfo);
  if mTree = nil then
  begin
    Exit;
  end;
  mContext := TRttiContext.Create;
  try
    mWalk := TAtlasVirtualTree.Open(mContext, mTree);
    if not (mWalk.CanWalk and mWalk.HasNodeData) then
    begin
      AInfo := Format(cNoRtti, [mTree.ClassName, mWalk.Capabilities]);
      Exit;
    end;
    mNode := mWalk.First;
    mCount := 0;
    while (mNode <> nil) and (mCount < cMaxNodes) do
    begin
      if MessageOf(mContext, mWalk.DataOf(mNode), mMessage) and
        (mMessage.Severity <> TAtlasCompilerSeverity.Info) then
      begin
        AMessages := AMessages + [mMessage];
      end;
      mNode := mWalk.Next(mNode);
      Inc(mCount);
    end;
    AInfo := Format(cWalked, [mCount, Length(AMessages)]);
    Result := True;
  finally
    mContext.Free;
  end;
end;

end.