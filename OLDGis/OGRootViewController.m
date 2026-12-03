#import "OGRootViewController.h"
#import <MapKit/MapKit.h>
#import <CoreLocation/CoreLocation.h>

@interface OGRootViewController () <UITextFieldDelegate, CLLocationManagerDelegate>
@property (nonatomic, strong) MKMapView *mapView;
@property (nonatomic, strong) CLLocationManager *locationManager;
@property (nonatomic, strong) UITextField *searchField;
@property (nonatomic, strong) UILabel *statusTitleLabel;
@property (nonatomic, strong) UILabel *statusDetailLabel;
@property (nonatomic, strong) NSMutableArray<MKPointAnnotation *> *searchAnnotations;
@property (nonatomic, strong) MKLocalSearch *activeSearch;
@property (nonatomic, assign) BOOL hasCenteredOnUserLocation;
@end

@implementation OGRootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    self.searchAnnotations = [NSMutableArray array];

    self.mapView = [[MKMapView alloc] initWithFrame:self.view.bounds];
    self.mapView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.mapView.showsUserLocation = YES;
    [self.view addSubview:self.mapView];

    [self setupMapControls];

    self.locationManager = [[CLLocationManager alloc] init];
    self.locationManager.delegate = self;
    [self.locationManager requestWhenInUseAuthorization];
    [self.locationManager startUpdatingLocation];
}

- (void)setupMapControls {
    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;

    UIView *searchCard = [[UIView alloc] init];
    searchCard.translatesAutoresizingMaskIntoConstraints = NO;
    searchCard.backgroundColor = [UIColor whiteColor];
    searchCard.layer.cornerRadius = 14.0;
    searchCard.layer.shadowColor = [UIColor blackColor].CGColor;
    searchCard.layer.shadowOpacity = 0.14;
    searchCard.layer.shadowRadius = 12.0;
    searchCard.layer.shadowOffset = CGSizeMake(0, 4);
    [self.view addSubview:searchCard];

    UILabel *searchIcon = [[UILabel alloc] init];
    searchIcon.translatesAutoresizingMaskIntoConstraints = NO;
    searchIcon.text = @"⌕";
    searchIcon.font = [UIFont systemFontOfSize:28.0 weight:UIFontWeightRegular];
    searchIcon.textColor = [self secondaryTextColor];
    searchIcon.textAlignment = NSTextAlignmentCenter;
    [searchCard addSubview:searchIcon];

    self.searchField = [[UITextField alloc] init];
    self.searchField.translatesAutoresizingMaskIntoConstraints = NO;
    self.searchField.placeholder = @"Куда отправимся?";
    self.searchField.font = [UIFont systemFontOfSize:16.0];
    self.searchField.textColor = [self primaryTextColor];
    self.searchField.returnKeyType = UIReturnKeySearch;
    self.searchField.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.searchField.delegate = self;
    [searchCard addSubview:self.searchField];

    UIScrollView *categoryScrollView = [[UIScrollView alloc] init];
    categoryScrollView.translatesAutoresizingMaskIntoConstraints = NO;
    categoryScrollView.showsHorizontalScrollIndicator = NO;
    [self.view addSubview:categoryScrollView];

    UIStackView *categoryStack = [[UIStackView alloc] init];
    categoryStack.translatesAutoresizingMaskIntoConstraints = NO;
    categoryStack.axis = UILayoutConstraintAxisHorizontal;
    categoryStack.spacing = 8.0;
    [categoryScrollView addSubview:categoryStack];

    for (NSString *category in @[@"Кафе", @"Аптеки", @"Магазины", @"Банкоматы"]) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.translatesAutoresizingMaskIntoConstraints = NO;
        [button setTitle:category forState:UIControlStateNormal];
        [button setTitleColor:[self primaryTextColor] forState:UIControlStateNormal];
        button.titleLabel.font = [UIFont systemFontOfSize:14.0 weight:UIFontWeightMedium];
        button.backgroundColor = [UIColor whiteColor];
        button.layer.cornerRadius = 17.0;
        button.layer.shadowColor = [UIColor blackColor].CGColor;
        button.layer.shadowOpacity = 0.10;
        button.layer.shadowRadius = 7.0;
        button.layer.shadowOffset = CGSizeMake(0, 2);
        button.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        [button addTarget:self action:@selector(categoryButtonTapped:) forControlEvents:UIControlEventTouchUpInside];
        [categoryStack addArrangedSubview:button];
        [button.heightAnchor constraintEqualToConstant:36.0].active = YES;
    }

    UIView *informationCard = [[UIView alloc] init];
    informationCard.translatesAutoresizingMaskIntoConstraints = NO;
    informationCard.backgroundColor = [UIColor whiteColor];
    informationCard.layer.cornerRadius = 20.0;
    informationCard.layer.shadowColor = [UIColor blackColor].CGColor;
    informationCard.layer.shadowOpacity = 0.16;
    informationCard.layer.shadowRadius = 14.0;
    informationCard.layer.shadowOffset = CGSizeMake(0, 4);
    [self.view addSubview:informationCard];

    self.statusTitleLabel = [[UILabel alloc] init];
    self.statusTitleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusTitleLabel.text = @"Карта вокруг вас";
    self.statusTitleLabel.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    self.statusTitleLabel.textColor = [self primaryTextColor];
    [informationCard addSubview:self.statusTitleLabel];

    self.statusDetailLabel = [[UILabel alloc] init];
    self.statusDetailLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.statusDetailLabel.text = @"Найдите кафе, аптеки и другие места";
    self.statusDetailLabel.font = [UIFont systemFontOfSize:13.0];
    self.statusDetailLabel.textColor = [self secondaryTextColor];
    self.statusDetailLabel.numberOfLines = 2;
    [informationCard addSubview:self.statusDetailLabel];

    UIButton *locationButton = [UIButton buttonWithType:UIButtonTypeSystem];
    locationButton.translatesAutoresizingMaskIntoConstraints = NO;
    [locationButton setTitle:@"◎" forState:UIControlStateNormal];
    [locationButton setTitleColor:[self primaryTextColor] forState:UIControlStateNormal];
    locationButton.titleLabel.font = [UIFont systemFontOfSize:26.0 weight:UIFontWeightMedium];
    locationButton.backgroundColor = [UIColor whiteColor];
    locationButton.layer.cornerRadius = 24.0;
    locationButton.layer.shadowColor = [UIColor blackColor].CGColor;
    locationButton.layer.shadowOpacity = 0.16;
    locationButton.layer.shadowRadius = 10.0;
    locationButton.layer.shadowOffset = CGSizeMake(0, 3);
    locationButton.accessibilityLabel = @"Моё местоположение";
    [locationButton addTarget:self action:@selector(centerOnUserLocation) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:locationButton];

    [NSLayoutConstraint activateConstraints:@[
        [searchCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16.0],
        [searchCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16.0],
        [searchCard.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:10.0],
        [searchCard.heightAnchor constraintEqualToConstant:54.0],

        [searchIcon.leadingAnchor constraintEqualToAnchor:searchCard.leadingAnchor constant:10.0],
        [searchIcon.centerYAnchor constraintEqualToAnchor:searchCard.centerYAnchor],
        [searchIcon.widthAnchor constraintEqualToConstant:34.0],

        [self.searchField.leadingAnchor constraintEqualToAnchor:searchIcon.trailingAnchor constant:6.0],
        [self.searchField.trailingAnchor constraintEqualToAnchor:searchCard.trailingAnchor constant:-12.0],
        [self.searchField.topAnchor constraintEqualToAnchor:searchCard.topAnchor],
        [self.searchField.bottomAnchor constraintEqualToAnchor:searchCard.bottomAnchor],

        [categoryScrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16.0],
        [categoryScrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [categoryScrollView.topAnchor constraintEqualToAnchor:searchCard.bottomAnchor constant:10.0],
        [categoryScrollView.heightAnchor constraintEqualToConstant:38.0],

        [categoryStack.leadingAnchor constraintEqualToAnchor:categoryScrollView.contentLayoutGuide.leadingAnchor],
        [categoryStack.trailingAnchor constraintEqualToAnchor:categoryScrollView.contentLayoutGuide.trailingAnchor constant:-16.0],
        [categoryStack.topAnchor constraintEqualToAnchor:categoryScrollView.contentLayoutGuide.topAnchor],
        [categoryStack.bottomAnchor constraintEqualToAnchor:categoryScrollView.contentLayoutGuide.bottomAnchor],
        [categoryStack.heightAnchor constraintEqualToAnchor:categoryScrollView.frameLayoutGuide.heightAnchor],

        [informationCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12.0],
        [informationCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12.0],
        [informationCard.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-8.0],
        [informationCard.heightAnchor constraintEqualToConstant:112.0],

        [self.statusTitleLabel.leadingAnchor constraintEqualToAnchor:informationCard.leadingAnchor constant:18.0],
        [self.statusTitleLabel.trailingAnchor constraintEqualToAnchor:informationCard.trailingAnchor constant:-18.0],
        [self.statusTitleLabel.topAnchor constraintEqualToAnchor:informationCard.topAnchor constant:20.0],

        [self.statusDetailLabel.leadingAnchor constraintEqualToAnchor:self.statusTitleLabel.leadingAnchor],
        [self.statusDetailLabel.trailingAnchor constraintEqualToAnchor:self.statusTitleLabel.trailingAnchor],
        [self.statusDetailLabel.topAnchor constraintEqualToAnchor:self.statusTitleLabel.bottomAnchor constant:6.0],

        [locationButton.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20.0],
        [locationButton.bottomAnchor constraintEqualToAnchor:informationCard.topAnchor constant:-14.0],
        [locationButton.widthAnchor constraintEqualToConstant:48.0],
        [locationButton.heightAnchor constraintEqualToConstant:48.0]
    ]];
}

- (UIColor *)primaryTextColor {
    return [UIColor colorWithRed:0.12 green:0.15 blue:0.18 alpha:1.0];
}

- (UIColor *)secondaryTextColor {
    return [UIColor colorWithRed:0.43 green:0.47 blue:0.50 alpha:1.0];
}

- (void)categoryButtonTapped:(UIButton *)sender {
    NSString *query = sender.currentTitle;
    self.searchField.text = query;
    [self searchForQuery:query];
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
    CLLocation *location = self.locationManager.location;
    if (!location) {
        [self.locationManager requestWhenInUseAuthorization];
        [self.locationManager startUpdatingLocation];
        self.statusTitleLabel.text = @"Определяем местоположение…";
        self.statusDetailLabel.text = @"Проверьте разрешение на геолокацию";
        return;
    }

    MKCoordinateRegion region = MKCoordinateRegionMakeWithDistance(location.coordinate, 1200.0, 1200.0);
    [self.mapView setRegion:region animated:YES];
}

- (void)locationManager:(CLLocationManager *)manager didUpdateLocations:(NSArray<CLLocation *> *)locations {
    (void)manager;
    if (self.hasCenteredOnUserLocation || self.searchAnnotations.count > 0) return;

    CLLocation *location = locations.lastObject;
    if (!location) return;

    self.hasCenteredOnUserLocation = YES;
    MKCoordinateRegion region = MKCoordinateRegionMakeWithDistance(location.coordinate, 1800.0, 1800.0);
    [self.mapView setRegion:region animated:YES];
}

- (void)locationManager:(CLLocationManager *)manager didFailWithError:(NSError *)error {
    (void)manager;
    if (error.code == kCLErrorDenied) {
        self.statusTitleLabel.text = @"Доступ к геопозиции запрещён";
        self.statusDetailLabel.text = @"Разрешите доступ в настройках iPhone";
    } else if (error.code != kCLErrorLocationUnknown) {
        self.statusTitleLabel.text = @"Геопозиция недоступна";
        self.statusDetailLabel.text = error.localizedDescription;
    }
}

@end
