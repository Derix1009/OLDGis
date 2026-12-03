#import "OGRootViewController.h"
#import <MapKit/MapKit.h>
#import <CoreLocation/CoreLocation.h>

@interface OGRootViewController () <UITextFieldDelegate, CLLocationManagerDelegate>
@property (nonatomic, strong) MKMapView *mapView;
@property (nonatomic, strong) CLLocationManager *locationManager;
@property (nonatomic, strong) CLLocation *lastUserLocation;
@property (nonatomic, strong) UIView *bottomSheet;
@property (nonatomic, strong) UIButton *sheetHandleButton;
@property (nonatomic, strong) UIButton *locationButton;
@property (nonatomic, strong) NSLayoutConstraint *bottomSheetHeightConstraint;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UILabel *statusTitleLabel;
@property (nonatomic, strong) UILabel *statusDetailLabel;
@property (nonatomic, strong) NSMutableArray<MKPointAnnotation *> *searchAnnotations;
@property (nonatomic, strong) MKLocalSearch *activeSearch;
@property (nonatomic, assign) BOOL hasCenteredOnUserLocation;
@property (nonatomic, assign) BOOL shouldCenterOnNextLocation;
@property (nonatomic, assign) BOOL isSheetExpanded;
@property (nonatomic, assign) BOOL isDraggingSheet;
@property (nonatomic, assign) CGFloat sheetHeightAtPanStart;
@end

@implementation OGRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [self panelColor];
    self.searchAnnotations = [NSMutableArray array];

    [self setupMap];
    [self setupMapControls];

    self.locationManager = [[CLLocationManager alloc] init];
    self.locationManager.delegate = self;
    self.locationManager.desiredAccuracy = kCLLocationAccuracyBest;
    [self handleAuthorizationStatus:[CLLocationManager authorizationStatus]];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.bottomSheetHeightConstraint && !self.isDraggingSheet) {
        self.bottomSheetHeightConstraint.constant = [self heightForBottomSheetState];
    }
}

- (void)setupMap {
    self.mapView = [[MKMapView alloc] initWithFrame:CGRectZero];
    self.mapView.translatesAutoresizingMaskIntoConstraints = NO;
    self.mapView.mapType = MKMapTypeMutedStandard;
    self.mapView.showsUserLocation = YES;
    [self.view addSubview:self.mapView];

    UIView *mapTint = [[UIView alloc] init];
    mapTint.translatesAutoresizingMaskIntoConstraints = NO;
    mapTint.backgroundColor = [UIColor colorWithRed:0.08 green:0.06 blue:0.15 alpha:0.38];
    mapTint.userInteractionEnabled = NO;
    [self.view addSubview:mapTint];

    [NSLayoutConstraint activateConstraints:@[
        [self.mapView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.mapView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.mapView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.mapView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [mapTint.leadingAnchor constraintEqualToAnchor:self.mapView.leadingAnchor],
        [mapTint.trailingAnchor constraintEqualToAnchor:self.mapView.trailingAnchor],
        [mapTint.topAnchor constraintEqualToAnchor:self.mapView.topAnchor],
        [mapTint.bottomAnchor constraintEqualToAnchor:self.mapView.bottomAnchor]
    ]];
}

- (void)setupMapControls {
    self.bottomSheet = [[UIView alloc] init];
    self.bottomSheet.translatesAutoresizingMaskIntoConstraints = NO;
    self.bottomSheet.backgroundColor = [self panelColor];
    self.bottomSheet.layer.cornerRadius = 24.0;
    self.bottomSheet.clipsToBounds = YES;
    [self.view addSubview:self.bottomSheet];

    self.isSheetExpanded = NO;
    self.sheetHandleButton = [UIButton buttonWithType:UIButtonTypeCustom];
    self.sheetHandleButton.translatesAutoresizingMaskIntoConstraints = NO;
    self.sheetHandleButton.accessibilityLabel = @"Развернуть панель";
    self.sheetHandleButton.accessibilityHint = @"Нажмите или потяните, чтобы изменить размер панели";
    [self.sheetHandleButton addTarget:self action:@selector(toggleBottomSheet) forControlEvents:UIControlEventTouchUpInside];
    [self.bottomSheet addSubview:self.sheetHandleButton];

    UIPanGestureRecognizer *sheetPanGesture = [[UIPanGestureRecognizer alloc] initWithTarget:self
                                                                                       action:@selector(handleBottomSheetPan:)];
    [self.sheetHandleButton addGestureRecognizer:sheetPanGesture];

    UIView *handle = [[UIView alloc] init];
    handle.translatesAutoresizingMaskIntoConstraints = NO;
    handle.backgroundColor = [UIColor colorWithWhite:0.35 alpha:1.0];
    handle.layer.cornerRadius = 2.0;
    [self.sheetHandleButton addSubview:handle];

    UIScrollView *contentScrollView = [[UIScrollView alloc] init];
    contentScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    contentScrollView.showsVerticalScrollIndicator = NO;
    [self.bottomSheet addSubview:contentScrollView];

    UIStackView *contentStack = [[UIStackView alloc] init];
    contentStack.translatesAutoresizingMaskIntoConstraints = NO;
    contentStack.axis = UILayoutConstraintAxisVertical;
    contentStack.spacing = 10.0;
    [contentScrollView addSubview:contentStack];

    [contentStack addArrangedSubview:[self makeSearchCard]];
    [contentStack addArrangedSubview:[self makeLocationCard]];
    [contentStack addArrangedSubview:[self makeSectionTitle:@"Популярные места"]];
    [contentStack addArrangedSubview:[self makeCategoryScrollView]];
    [contentStack addArrangedSubview:[self makeSectionTitle:@"Интересное рядом"]];
    [contentStack addArrangedSubview:[self makeNearbyCard]];

    UIView *bottomNavigation = [self makeBottomNavigation];
    [self.bottomSheet addSubview:bottomNavigation];
    self.bottomSheetHeightConstraint = [self.bottomSheet.heightAnchor constraintEqualToConstant:0.0];

    self.locationButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.locationButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.locationButton setTitle:@"◎" forState:UIControlStateNormal];
    [self.locationButton setTitleColor:[self accentColor] forState:UIControlStateNormal];
    self.locationButton.titleLabel.font = [UIFont systemFontOfSize:25.0 weight:UIFontWeightMedium];
    self.locationButton.backgroundColor = [self cardColor];
    self.locationButton.layer.cornerRadius = 24.0;
    self.locationButton.layer.shadowColor = [UIColor blackColor].CGColor;
    self.locationButton.layer.shadowOpacity = 0.28;
    self.locationButton.layer.shadowRadius = 9.0;
    self.locationButton.layer.shadowOffset = CGSizeMake(0.0, 3.0);
    self.locationButton.accessibilityLabel = @"Моё местоположение";
    [self.locationButton addTarget:self action:@selector(centerOnUserLocation) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.locationButton];

    [NSLayoutConstraint activateConstraints:@[
        [self.bottomSheet.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.bottomSheet.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.bottomSheet.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        self.bottomSheetHeightConstraint,

        [self.sheetHandleButton.leadingAnchor constraintEqualToAnchor:self.bottomSheet.leadingAnchor],
        [self.sheetHandleButton.trailingAnchor constraintEqualToAnchor:self.bottomSheet.trailingAnchor],
        [self.sheetHandleButton.topAnchor constraintEqualToAnchor:self.bottomSheet.topAnchor],
        [self.sheetHandleButton.heightAnchor constraintEqualToConstant:28.0],
        [handle.centerXAnchor constraintEqualToAnchor:self.sheetHandleButton.centerXAnchor],
        [handle.centerYAnchor constraintEqualToAnchor:self.sheetHandleButton.centerYAnchor],
        [handle.widthAnchor constraintEqualToConstant:38.0],
        [handle.heightAnchor constraintEqualToConstant:4.0],

        [contentScrollView.leadingAnchor constraintEqualToAnchor:self.bottomSheet.leadingAnchor],
        [contentScrollView.trailingAnchor constraintEqualToAnchor:self.bottomSheet.trailingAnchor],
        [contentScrollView.topAnchor constraintEqualToAnchor:self.sheetHandleButton.bottomAnchor],
        [contentScrollView.bottomAnchor constraintEqualToAnchor:bottomNavigation.topAnchor],

        [contentStack.leadingAnchor constraintEqualToAnchor:contentScrollView.contentLayoutGuide.leadingAnchor constant:16.0],
        [contentStack.trailingAnchor constraintEqualToAnchor:contentScrollView.contentLayoutGuide.trailingAnchor constant:-16.0],
        [contentStack.topAnchor constraintEqualToAnchor:contentScrollView.contentLayoutGuide.topAnchor constant:4.0],
        [contentStack.bottomAnchor constraintEqualToAnchor:contentScrollView.contentLayoutGuide.bottomAnchor constant:-12.0],
        [contentStack.widthAnchor constraintEqualToAnchor:contentScrollView.frameLayoutGuide.widthAnchor constant:-32.0],

        [bottomNavigation.leadingAnchor constraintEqualToAnchor:self.bottomSheet.leadingAnchor],
        [bottomNavigation.trailingAnchor constraintEqualToAnchor:self.bottomSheet.trailingAnchor],
        [bottomNavigation.bottomAnchor constraintEqualToAnchor:self.bottomSheet.bottomAnchor],
        [bottomNavigation.heightAnchor constraintEqualToConstant:58.0],

        [self.locationButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18.0],
        [self.locationButton.bottomAnchor constraintEqualToAnchor:self.bottomSheet.topAnchor constant:-14.0],
        [self.locationButton.widthAnchor constraintEqualToConstant:48.0],
        [self.locationButton.heightAnchor constraintEqualToConstant:48.0]
    ]];
}

- (CGFloat)heightForBottomSheetState {
    CGFloat viewHeight = CGRectGetHeight(self.view.bounds);
    return self.isSheetExpanded ? viewHeight * 0.66 : MAX(160.0, viewHeight * 0.40);
}

- (void)toggleBottomSheet {
    [self setBottomSheetExpanded:!self.isSheetExpanded animated:YES];
}

- (void)setBottomSheetExpanded:(BOOL)expanded animated:(BOOL)animated {
    self.isDraggingSheet = NO;
    self.isSheetExpanded = expanded;
    self.sheetHandleButton.accessibilityLabel = expanded ? @"Свернуть панель" : @"Развернуть панель";
    self.bottomSheetHeightConstraint.constant = [self heightForBottomSheetState];

    void (^layoutChanges)(void) = ^{
        [self.view layoutIfNeeded];
    };
    if (animated) {
        [UIView animateWithDuration:0.28
                              delay:0.0
                            options:UIViewAnimationOptionCurveEaseInOut
                         animations:layoutChanges
                         completion:nil];
    } else {
        layoutChanges();
    }
}

- (void)handleBottomSheetPan:(UIPanGestureRecognizer *)gesture {
    CGFloat viewHeight = CGRectGetHeight(self.view.bounds);
    CGFloat collapsedHeight = MAX(160.0, viewHeight * 0.40);
    CGFloat expandedHeight = viewHeight * 0.66;

    if (gesture.state == UIGestureRecognizerStateBegan) {
        self.isDraggingSheet = YES;
        self.sheetHeightAtPanStart = self.bottomSheetHeightConstraint.constant;
    } else if (gesture.state == UIGestureRecognizerStateChanged) {
        CGFloat translation = [gesture translationInView:self.view].y;
        CGFloat proposedHeight = self.sheetHeightAtPanStart - translation;
        self.bottomSheetHeightConstraint.constant = MIN(expandedHeight, MAX(collapsedHeight, proposedHeight));
        [self.view layoutIfNeeded];
    } else if (gesture.state == UIGestureRecognizerStateEnded ||
               gesture.state == UIGestureRecognizerStateCancelled ||
               gesture.state == UIGestureRecognizerStateFailed) {
        CGFloat midpoint = (collapsedHeight + expandedHeight) / 2.0;
        CGFloat velocity = [gesture velocityInView:self.view].y;
        BOOL expand = self.bottomSheetHeightConstraint.constant >= midpoint;
        if (velocity < -450.0) expand = YES;
        if (velocity > 450.0) expand = NO;
        [self setBottomSheetExpanded:expand animated:YES];
    }
}

- (UIView *)makeSearchCard {
    UIView *searchCard = [[UIView alloc] init];
    searchCard.translatesAutoresizingMaskIntoConstraints = NO;
    searchCard.backgroundColor = [self cardColor];
    searchCard.layer.cornerRadius = 14.0;

    UILabel *searchIcon = [[UILabel alloc] init];
    searchIcon.translatesAutoresizingMaskIntoConstraints = NO;
    searchIcon.text = @"⌕";
    searchIcon.font = [UIFont systemFontOfSize:29.0 weight:UIFontWeightRegular];
    searchIcon.textColor = [self secondaryTextColor];
    searchIcon.textAlignment = NSTextAlignmentCenter;
    [searchCard addSubview:searchIcon];

    self.searchField = [[UITextField alloc] init];
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchField.placeholder = @"Поиск";
    self.searchField.font = [UIFont systemFontOfSize:18.0];
    self.searchField.textColor = [self primaryTextColor];
    self.searchField.tintColor = [self accentColor];
    self.searchField.keyboardAppearance = UIKeyboardAppearanceDark;
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.delegate = self;
    [searchCard addSubview:self.searchField];

    [NSLayoutConstraint activateConstraints:@[
        [searchCard.heightAnchor constraintEqualToConstant:52.0],
        [searchIcon.leadingAnchor constraintEqualToAnchor:searchCard.leadingAnchor constant:10.0],
        [searchIcon.centerYAnchor constraintEqualToAnchor:searchCard.centerYAnchor],
        [searchIcon.widthAnchor constraintEqualToConstant:34.0],
        [self.searchField.leadingAnchor constraintEqualToAnchor:searchIcon.trailingAnchor constant:6.0],
        [self.searchField.trailingAnchor constraintEqualToAnchor:searchCard.trailingAnchor constant:-14.0],
        [self.searchField.topAnchor constraintEqualToAnchor:searchCard.topAnchor],
        [self.searchField.bottomAnchor constraintEqualToAnchor:searchCard.bottomAnchor]
    ]];
    return searchCard;
}

- (UIView *)makeLocationCard {
    UIView *locationCard = [[UIView alloc] init];
    locationCard.translatesAutoresizingMaskIntoConstraints = NO;
    locationCard.backgroundColor = [self cardColor];
    locationCard.layer.cornerRadius = 14.0;

    UILabel *locationIcon = [[UILabel alloc] init];
    locationIcon.translatesAutoresizingMaskIntoConstraints = NO;
    locationIcon.text = @"⌖";
    locationIcon.font = [UIFont systemFontOfSize:25.0 weight:UIFontWeightRegular];
    locationIcon.textColor = [self accentColor];
    locationIcon.textAlignment = NSTextAlignmentCenter;
    [locationCard addSubview:locationIcon];

    self.statusTitleLabel = [[UILabel alloc] init];
    self.statusTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusTitleLabel.text = @"Ищем геопозицию…";
    self.statusTitleLabel.font = [UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold];
    self.statusTitleLabel.textColor = [self primaryTextColor];
    self.statusTitleLabel.numberOfLines = 1;
    [locationCard addSubview:self.statusTitleLabel];

    self.statusDetailLabel = [[UILabel alloc] init];
    self.statusDetailLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusDetailLabel.text = @"Разрешите доступ, чтобы найти вас на карте";
    self.statusDetailLabel.font = [UIFont systemFontOfSize:12.0];
    self.statusDetailLabel.textColor = [self secondaryTextColor];
    self.statusDetailLabel.numberOfLines = 2;
    [locationCard addSubview:self.statusDetailLabel];

    [NSLayoutConstraint activateConstraints:@[
        [locationCard.heightAnchor constraintGreaterThanOrEqualToConstant:60.0],
        [locationIcon.leadingAnchor constraintEqualToAnchor:locationCard.leadingAnchor constant:10.0],
        [locationIcon.centerYAnchor constraintEqualToAnchor:locationCard.centerYAnchor],
        [locationIcon.widthAnchor constraintEqualToConstant:38.0],
        [self.statusTitleLabel.leadingAnchor constraintEqualToAnchor:locationIcon.trailingAnchor constant:8.0],
        [self.statusTitleLabel.trailingAnchor constraintEqualToAnchor:locationCard.trailingAnchor constant:-12.0],
        [self.statusTitleLabel.topAnchor constraintEqualToAnchor:locationCard.topAnchor constant:12.0],
        [self.statusDetailLabel.leadingAnchor constraintEqualToAnchor:self.statusTitleLabel.leadingAnchor],
        [self.statusDetailLabel.trailingAnchor constraintEqualToAnchor:self.statusTitleLabel.trailingAnchor],
        [self.statusDetailLabel.topAnchor constraintEqualToAnchor:self.statusTitleLabel.bottomAnchor constant:3.0],
        [self.statusDetailLabel.bottomAnchor constraintLessThanOrEqualToAnchor:locationCard.bottomAnchor constant:-10.0]
    ]];
    return locationCard;
}

- (UILabel *)makeSectionTitle:(NSString *)title {
    UILabel *label = [[UILabel alloc] init];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = title;
    label.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    label.textColor = [self primaryTextColor];
    [label.heightAnchor constraintEqualToConstant:22.0].active = YES;
    return label;
}

- (UIScrollView *)makeCategoryScrollView {
    UIScrollView *scrollView = [[UIScrollView alloc] init];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.showsHorizontalScrollIndicator = NO;

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisHorizontal;
    stack.spacing = 10.0;
    [scrollView addSubview:stack];

    NSArray<NSArray<NSString *> *> *categories = @[
        @[@"Кафе", @"☕"],
        @[@"Аптеки", @"✚"],
        @[@"Магазины", @"▣"],
        @[@"Парки", @"✿"]
    ];
    for (NSArray<NSString *> *category in categories) {
        UIButton *button = [self makeCategoryButtonWithTitle:category[0] icon:category[1]];
        [button addTarget:self action:@selector(categoryButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [stack addArrangedSubview:button];
        [button.widthAnchor constraintEqualToConstant:104.0].active = YES;
    }

    [NSLayoutConstraint activateConstraints:@[
        [scrollView.heightAnchor constraintEqualToConstant:86.0],
        [stack.leadingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.topAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:scrollView.contentLayoutGuide.bottomAnchor],
        [stack.heightAnchor constraintEqualToAnchor:scrollView.frameLayoutGuide.heightAnchor]
    ]];
    return scrollView;
}

- (UIButton *)makeCategoryButtonWithTitle:(NSString *)title icon:(NSString *)icon {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    button.backgroundColor = [self cardColor];
    button.layer.cornerRadius = 14.0;
    button.accessibilityLabel = title;
    [button.heightAnchor constraintEqualToConstant:86.0].active = YES;

    UILabel *iconLabel = [[UILabel alloc] init];
    iconLabel.translatesAutoresizingMaskIntoConstraints = NO;
    iconLabel.text = icon;
    iconLabel.font = [UIFont systemFontOfSize:25.0 weight:UIFontWeightMedium];
    iconLabel.textColor = [self accentColor];
    iconLabel.textAlignment = NSTextAlignmentCenter;
    [button addSubview:iconLabel];

    UILabel *titleLabel = [[UILabel alloc] init];
    titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    titleLabel.text = title;
    titleLabel.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    titleLabel.textColor = [self primaryTextColor];
    titleLabel.textAlignment = NSTextAlignmentCenter;
    titleLabel.adjustsFontSizeToFitWidth = YES;
    [button addSubview:titleLabel];

    [NSLayoutConstraint activateConstraints:@[
        [iconLabel.topAnchor constraintEqualToAnchor:button.topAnchor constant:10.0],
        [iconLabel.centerXAnchor constraintEqualToAnchor:button.centerXAnchor],
        [iconLabel.heightAnchor constraintEqualToConstant:31.0],
        [iconLabel.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:4.0],
        [iconLabel.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-4.0],
        [titleLabel.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:4.0],
        [titleLabel.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-4.0],
        [titleLabel.topAnchor constraintEqualToAnchor:iconLabel.bottomAnchor constant:4.0],
        [titleLabel.bottomAnchor constraintLessThanOrEqualToAnchor:button.bottomAnchor constant:-8.0]
    ]];
    return button;
}

- (UIView *)makeNearbyCard {
    UIView *card = [[UIView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    card.backgroundColor = [self cardColor];
    card.layer.cornerRadius = 14.0;
    [card.heightAnchor constraintGreaterThanOrEqualToConstant:58.0].active = YES;

    UILabel *title = [[UILabel alloc] init];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    title.text = @"Откройте места на карте";
    title.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
    title.textColor = [self primaryTextColor];
    [card addSubview:title];

    UILabel *detail = [[UILabel alloc] init];
    detail.translatesAutoresizingMaskIntoConstraints = NO;
    detail.text = @"Выберите категорию или найдите адрес";
    detail.font = [UIFont systemFontOfSize:12.0];
    detail.textColor = [self secondaryTextColor];
    detail.numberOfLines = 2;
    [card addSubview:detail];

    [NSLayoutConstraint activateConstraints:@[
        [title.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14.0],
        [title.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14.0],
        [title.topAnchor constraintEqualToAnchor:card.topAnchor constant:10.0],
        [detail.leadingAnchor constraintEqualToAnchor:title.leadingAnchor],
        [detail.trailingAnchor constraintEqualToAnchor:title.trailingAnchor],
        [detail.topAnchor constraintEqualToAnchor:title.bottomAnchor constant:3.0],
        [detail.bottomAnchor constraintLessThanOrEqualToAnchor:card.bottomAnchor constant:-9.0]
    ]];
    return card;
}

- (UIView *)makeBottomNavigation {
    UIView *navigation = [[UIView alloc] init];
    navigation.translatesAutoresizingMaskIntoConstraints = NO;
    navigation.backgroundColor = [UIColor colorWithWhite:0.105 alpha:1.0];

    UIView *separator = [[UIView alloc] init];
    separator.translatesAutoresizingMaskIntoConstraints = NO;
    separator.backgroundColor = [UIColor colorWithWhite:0.20 alpha:1.0];
    [navigation addSubview:separator];

    UIStackView *items = [[UIStackView alloc] init];
    items.translatesAutoresizingMaskIntoConstraints = NO;
    items.axis = UILayoutConstraintAxisHorizontal;
    items.distribution = UIStackViewDistributionFillEqually;
    [navigation addSubview:items];

    NSArray<NSArray<NSString *> *> *tabs = @[
        @[@"⌖", @"Карта"],
        @[@"⌕", @"Поиск"],
        @[@"♡", @"Места"],
        @[@"⋯", @"Ещё"]
    ];
    [tabs enumerateObjectsUsingBlock:^(NSArray<NSString *> *tab, NSUInteger index, BOOL *stop) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.tag = (NSInteger)index;
        button.titleLabel.numberOfLines = 2;
        button.titleLabel.textAlignment = NSTextAlignmentCenter;
        button.titleLabel.font = [UIFont systemFontOfSize:11.0 weight:UIFontWeightMedium];
        button.titleLabel.lineBreakMode = NSLineBreakByWordWrapping;
        [button setTitle:[NSString stringWithFormat:@"%@\n%@", tab[0], tab[1]] forState:UIControlStateNormal];
        [button setTitleColor:index == 0 ? [self accentColor] : [self secondaryTextColor]
                     forState:UIControlStateNormal];
        [button addTarget:self action:@selector(tabButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [items addArrangedSubview:button];
    }];

    [NSLayoutConstraint activateConstraints:@[
        [separator.leadingAnchor constraintEqualToAnchor:navigation.leadingAnchor],
        [separator.trailingAnchor constraintEqualToAnchor:navigation.trailingAnchor],
        [separator.topAnchor constraintEqualToAnchor:navigation.topAnchor],
        [separator.heightAnchor constraintEqualToConstant:1.0],
        [items.leadingAnchor constraintEqualToAnchor:navigation.leadingAnchor],
        [items.trailingAnchor constraintEqualToAnchor:navigation.trailingAnchor],
        [items.topAnchor constraintEqualToAnchor:separator.bottomAnchor],
        [items.bottomAnchor constraintEqualToAnchor:navigation.bottomAnchor]
    ]];
    return navigation;
}

- (UIColor *)panelColor {
    return [UIColor colorWithWhite:0.075 alpha:1.0];
}

- (UIColor *)cardColor {
    return [UIColor colorWithWhite:0.15 alpha:1.0];
}

- (UIColor *)primaryTextColor {
    return [UIColor colorWithWhite:0.96 alpha:1.0];
}

- (UIColor *)secondaryTextColor {
    return [UIColor colorWithWhite:0.62 alpha:1.0];
}

- (UIColor *)accentColor {
    return [UIColor colorWithRed:0.29 green:0.72 blue:0.98 alpha:1.0];
}

- (void)categoryButtonTapped:(UIButton *)sender {
    NSString *query = sender.accessibilityLabel;
    self.searchField.text = query;
    [self searchForQuery:query];
}

- (void)tabButtonTapped:(UIButton *)sender {
    switch (sender.tag) {
        case 0:
            [self centerOnUserLocation];
            break;
        case 1:
            [self.searchField becomeFirstResponder];
            break;
        case 2:
            self.statusTitleLabel.text = @"Сохранённых мест пока нет";
            self.statusDetailLabel.text = @"Найденные места можно открыть на карте";
            break;
        default:
            self.statusTitleLabel.text = @"Исследуйте карту";
            self.statusDetailLabel.text = @"Введите адрес или выберите категорию";
            break;
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    [textField resignFirstResponder];
    [self searchForQuery:textField.text];
    return YES;
}

- (void)searchForQuery:(NSString *)query {
    NSString *trimmedQuery = [query stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (trimmedQuery.length == 0) {
        self.statusTitleLabel.text = @"Введите запрос";
        self.statusDetailLabel.text = @"Можно искать адреса и организации";
        return;
    }

    [self.activeSearch cancel];
    self.statusTitleLabel.text = @"Ищем места…";
    self.statusDetailLabel.text = trimmedQuery;

    MKLocalSearchRequest *request = [[MKLocalSearchRequest alloc] init];
    request.naturalLanguageQuery = trimmedQuery;
    request.region = self.mapView.region;
    MKLocalSearch *search = [[MKLocalSearch alloc] initWithRequest:request];
    self.activeSearch = search;

    __weak typeof(self) weakSelf = self;
    [search startWithCompletionHandler:^(MKLocalSearchResponse *response, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) strongSelf = weakSelf;
            if (!strongSelf || strongSelf.activeSearch != search) return;
            strongSelf.activeSearch = nil;

            if (error) {
                strongSelf.statusTitleLabel.text = @"Не удалось выполнить поиск";
                strongSelf.statusDetailLabel.text = error.localizedDescription;
                return;
            }

            if (!response) {
                strongSelf.statusTitleLabel.text = @"Не удалось выполнить поиск";
                strongSelf.statusDetailLabel.text = @"Попробуйте ещё раз";
                return;
            }

            [strongSelf.mapView removeAnnotations:strongSelf.searchAnnotations];
            [strongSelf.searchAnnotations removeAllObjects];

            for (MKMapItem *item in response.mapItems) {
                MKPointAnnotation *pin = [[MKPointAnnotation alloc] init];
                pin.coordinate = item.placemark.coordinate;
                pin.title = item.name;
                pin.subtitle = item.placemark.title;
                [strongSelf.searchAnnotations addObject:pin];
            }

            [strongSelf.mapView addAnnotations:strongSelf.searchAnnotations];
            if (strongSelf.searchAnnotations.count > 0) {
                [strongSelf.mapView showAnnotations:strongSelf.searchAnnotations animated:YES];
                strongSelf.statusTitleLabel.text = [NSString stringWithFormat:@"Найдено мест: %lu",
                                                    (unsigned long)strongSelf.searchAnnotations.count];
                strongSelf.statusDetailLabel.text = @"Нажмите на метку, чтобы узнать подробности";
            } else {
                strongSelf.statusTitleLabel.text = @"Ничего не найдено";
                strongSelf.statusDetailLabel.text = @"Попробуйте изменить запрос";
            }
        });
    }];
}

- (void)centerOnUserLocation {
    CLAuthorizationStatus status = [CLLocationManager authorizationStatus];
    if (status == kCLAuthorizationStatusNotDetermined) {
        self.shouldCenterOnNextLocation = YES;
        self.statusTitleLabel.text = @"Запрашиваем разрешение…";
        self.statusDetailLabel.text = @"Разрешите OLDGis доступ к геопозиции";
        [self.locationManager requestWhenInUseAuthorization];
        return;
    }

    if (status == kCLAuthorizationStatusDenied || status == kCLAuthorizationStatusRestricted) {
        self.statusTitleLabel.text = @"Геопозиция выключена";
        self.statusDetailLabel.text = @"Нажмите, чтобы открыть настройки приложения";
        NSURL *settingsURL = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
        [[UIApplication sharedApplication] openURL:settingsURL options:@{} completionHandler:nil];
        return;
    }

    self.shouldCenterOnNextLocation = YES;
    if (self.lastUserLocation) {
        [self centerMapOnLocation:self.lastUserLocation];
    } else {
        self.statusTitleLabel.text = @"Определяем местоположение…";
        self.statusDetailLabel.text = @"Подождите немного и попробуйте снова";
        [self.locationManager startUpdatingLocation];
    }
}

- (void)handleAuthorizationStatus:(CLAuthorizationStatus)status {
    if (![CLLocationManager locationServicesEnabled]) {
        [self.locationManager stopUpdatingLocation];
        self.statusTitleLabel.text = @"Службы геолокации выключены";
        self.statusDetailLabel.text = @"Включите их в настройках iPhone";
        return;
    }

    switch (status) {
        case kCLAuthorizationStatusNotDetermined:
            self.statusTitleLabel.text = @"Разрешить геопозицию";
            self.statusDetailLabel.text = @"Она нужна, чтобы показать вас на карте";
            [self.locationManager requestWhenInUseAuthorization];
            break;
        case kCLAuthorizationStatusAuthorizedWhenInUse:
        case kCLAuthorizationStatusAuthorizedAlways:
            self.statusTitleLabel.text = @"Определяем местоположение…";
            self.statusDetailLabel.text = @"Это может занять несколько секунд";
            [self.locationManager startUpdatingLocation];
            break;
        case kCLAuthorizationStatusDenied:
            [self.locationManager stopUpdatingLocation];
            self.statusTitleLabel.text = @"Доступ к геопозиции запрещён";
            self.statusDetailLabel.text = @"Нажмите кнопку геопозиции, чтобы открыть настройки";
            break;
        case kCLAuthorizationStatusRestricted:
            [self.locationManager stopUpdatingLocation];
            self.statusTitleLabel.text = @"Геопозиция недоступна";
            self.statusDetailLabel.text = @"Доступ ограничен настройками устройства";
            break;
    }
}

- (void)locationManager:(CLLocationManager *)manager didChangeAuthorizationStatus:(CLAuthorizationStatus)status {
    (void)manager;
    [self handleAuthorizationStatus:status];
}

- (void)locationManagerDidChangeAuthorization:(CLLocationManager *)manager {
    if (@available(iOS 14.0, *)) {
        [self handleAuthorizationStatus:manager.authorizationStatus];
    }
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations {
    (void)manager;
    CLLocation *location = locations.lastObject;
    if (!location || !CLLocationCoordinate2DIsValid(location.coordinate) || location.horizontalAccuracy < 0.0 ||
        [[NSDate date] timeIntervalSinceDate:location.timestamp] > 120.0) {
        return;
    }

    self.lastUserLocation = location;
    if (self.searchField.text.length == 0 && self.searchAnnotations.count == 0) {
        self.statusTitleLabel.text = @"Ваше местоположение";
        if (location.horizontalAccuracy > 0.0) {
            self.statusDetailLabel.text = [NSString stringWithFormat:@"Точность около %.0f м",
                                           location.horizontalAccuracy];
        } else {
            self.statusDetailLabel.text = @"Геопозиция обновлена";
        }
    }

    if (self.shouldCenterOnNextLocation ||
        (!self.hasCenteredOnUserLocation && self.searchAnnotations.count == 0)) {
        [self centerMapOnLocation:location];
    }
}

- (void)centerMapOnLocation:(CLLocation *)location {
    if (!CLLocationCoordinate2DIsValid(location.coordinate)) return;
    MKCoordinateRegion region = MKCoordinateRegionMakeWithDistance(location.coordinate, 1400.0, 1400.0);
    [self.mapView setRegion:region animated:YES];
    self.hasCenteredOnUserLocation = YES;
    self.shouldCenterOnNextLocation = NO;
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error {
    (void)manager;
    if (error.code == kCLErrorDenied) {
        [self handleAuthorizationStatus:[CLLocationManager authorizationStatus]];
    } else if (error.code != kCLErrorLocationUnknown && self.searchAnnotations.count == 0) {
        self.statusTitleLabel.text = @"Геопозиция недоступна";
        self.statusDetailLabel.text = error.localizedDescription;
    }
}

@end
