/// <summary>Klappliste „Für alle“ bzw. Gruppe an einem Kommentarfeld, reine VCL (#2436).</summary>
/// <remarks>
/// Zeigt eine IAtlasAudienceChoice und gibt die Wahl dorthin zurück; Gruppen mit Schloss. Ohne Auswahl (GitHub) ist sie
/// ausgeblendet. Nennt der Tracker dem Benutzer keine Gruppen, erklärt es der Hint.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.AudiencePicker;

interface

uses
  System.Classes,
  Vcl.Controls,
  Atlas.Vcl.Options.ChoiceBox,
  Atlas.IDE.Tracker.Issues.Contract.AudienceChoice,
  Atlas.IDE.Tracker.Issues.Contract.Visibility;

type
  /// <summary>Wer sieht den Kommentar?</summary>
  TAtlasAudiencePicker = class(TAtlasChoiceBox)
  public const
    /// <summary>Breite in logischen Pixeln (96 dpi).</summary>
    cWidth = 150;
  strict private
    /// <summary>Gezeigte Auswahl; nil = ausgeblendet.</summary>
    FSource: IAtlasAudienceChoice;
    /// <summary>Der Benutzer hat gewählt; nil ohne.</summary>
    FOnPicked: TNotifyEvent;
    /// <summary>Zeilen, Wahl und Hint aus FSource übernehmen.</summary>
    procedure ShowRows;
    /// <summary>Zeile gewählt.</summary>
    procedure Picked(Sender: TObject);
  public
    /// <summary>Ausgeblendet, bis Bind eine Auswahl bringt.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Löst die Auswahl.</summary>
    destructor Destroy; override;
    /// <summary>AChoice zeigen und ihre Gruppen lesen lassen; nil blendet aus.</summary>
    procedure Bind(const AChoice: IAtlasAudienceChoice);
    /// <summary>Für wen der Kommentar geschrieben wird; ohne Auswahl wie im Projekt vorgegeben.</summary>
    function Audience: TAtlasCommentAudience;
    /// <summary>Der Benutzer hat eine Zeile gewählt.</summary>
    property OnPicked: TNotifyEvent read FOnPicked write FOnPicked;
    /// <summary>Gezeigte Auswahl; nil ohne.</summary>
    property Source: IAtlasAudienceChoice read FSource;
    /// <summary>Ausgeblendete Liste in AParent anlegen, in seiner Reihenfolge der Steuerelemente.</summary>
    class function CreateIn(AOwner: TComponent; AParent: TWinControl): TAtlasAudiencePicker; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

/// <summary>Zeile zu AGroup: „Für alle“ bzw. Schloss und Name.</summary>
function RowText(const AGroup: TAtlasCommentGroup): string;
begin
  if AGroup.IsEmpty then
  begin
    Exit(TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceEveryone));
  end;
  Result := TAtlasControlLocks.cLock + ' ' + AGroup.Name;
end;

{ TAtlasAudiencePicker }

constructor TAtlasAudiencePicker.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Visible := False;
  ShowHint := True;
  OnChange := Picked;
end;

destructor TAtlasAudiencePicker.Destroy;
begin
  if FSource <> nil then
  begin
    FSource.Unwatch;
  end;
  inherited Destroy;
end;

class function TAtlasAudiencePicker.CreateIn(AOwner: TComponent; AParent: TWinControl): TAtlasAudiencePicker;
begin
  Result := TAtlasAudiencePicker.Create(AOwner);
  Result.Parent := AParent;
  Result.AlignWithMargins := True;
  Result.Width := Result.ScaleValue(cWidth);
end;

procedure TAtlasAudiencePicker.Bind(const AChoice: IAtlasAudienceChoice);
begin
  if FSource <> nil then
  begin
    FSource.Unwatch;
  end;
  FSource := AChoice;
  Visible := AChoice <> nil;
  if AChoice <> nil then
  begin
    ShowRows;
    AChoice.Watch(ShowRows);
  end;
end;

procedure TAtlasAudiencePicker.ShowRows;
var
  mGroups: TArray<TAtlasCommentGroup>;
  mRows: TArray<string>;
  mIndex: Integer;
begin
  mGroups := FSource.Rows;
  SetLength(mRows, Length(mGroups));
  for mIndex := 0 to High(mGroups) do
  begin
    mRows[mIndex] := RowText(mGroups[mIndex]);
  end;
  SetChoices(mRows);
  Choice := FSource.Selected;
  if FSource.NoGroups then
  begin
    Hint := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceNoGroups);
  end
  else
  begin
    Hint := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentAudienceHint);
  end;
end;

procedure TAtlasAudiencePicker.Picked(Sender: TObject);
begin
  if FSource <> nil then
  begin
    FSource.Select(Choice);
  end;
  if Assigned(FOnPicked) then
  begin
    FOnPicked(Self);
  end;
end;

function TAtlasAudiencePicker.Audience: TAtlasCommentAudience;
begin
  Result := TAtlasCommentAudience.ProjectDefault;
  if FSource <> nil then
  begin
    Result := FSource.Audience;
  end;
end;

end.
