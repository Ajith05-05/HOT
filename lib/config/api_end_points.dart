class ApiEndPoints {
  static String otpGenerate = '5622/sms/GenerateOtpSMS';

  // API endpoints for login
  static String customerLogin = '5202/login';
  static String passwordLogin = '5202/login';
  static String otpLogin = '5202/otplogin';

  static String verifyOtp = '5622/sms/verifyotp';
  static String resetPassword = '5447/customer/updatepassword';

  // API endpoints for customer data CRUD
  static String customerCreate = '5447/customer/create';
  static String customerDetails = '9526/customer/getall';
  static String customerUpdate = '5447/customer/updatecustomer';
  static const String customerDelete = '5447/customer/invalid';

  //Filter API endpoints
  static String filterProduct = '8005/product/filterproducts';

  //Talents Storefront API endpoints
  static String getTalents = '8005/product/filterproducts';
  //  static const String getTalents = '9448/product/filterproducts';

  static String getTalentById = '9444/product/getbyid';
  static String getCategories = '9443/category/getall';
  //Change this to working API:
  static String updateTalent = '1047/mongoproduct/update';
  // audition
  static String auditionGetall = '7890/audition/getall';
  static String auditionCreate = '7891/audition/create';
  static String auditionEdit = '7891/audition/update';
  //payment 
  static String paymentUrl = '1230/api/pay';
  // concert seat holds / booking tickets
  static String ticketGetall = '7913/ticket/getall';
  static String ticketCreate = '7912/ticket/createticket';
  static String ticketUpdate = '7912/ticket/update';
  // managers
  static String managerGetall = '6553/manager/getall';
  // Search function api's
  static String getSearchResults = '9447/product/globalsearch';
  static String getSearchResultsOnEnter = '9447/product/searchresultspage';
  // Events API's
  static String filterTalentsForEvent = "1259/filter/getall";
  static String getEventCategories = "6561/eventcategories/getall";
  // static String getAllCustomerEvents = "6555/event/getall";
  static String submitEvent = "6554/event/create";
  static String editEvent = ":6554/event/update";

  // customer plans API's
  static String getAllCustomerPlans = "6562/customerplan/getall";

  // Order's API's
  static String getAllOrders = "9475/order/getall";
  static String getAllCustomerEvents = "9475/order/hotgetall";
  static String getOrderStatus = "9522/orderstatus/getall";
  static String updateOrder = "6558/statusupdate/update";
  static String orderStatusFlow = "9528/orderstatusflow/getall";
//upsert api
  static const String upsert = "5456/order/upsert";
  //Chats API's
  static String getAllChats = "9665/hotchathistory/getall";
  static String createChat = "9664/hotchathistory/create";
  static String updateChat = "9664/hotchathistory/update";

  //Notifications API's
  static String sendIndividualNotification = "9669/notification/individualchat";
  static String sendGroupNotification = "9669/notification/groupchat";

  //Feeds API
  static String createPosts = "9676/feeds/create";
  static String getallPosts = "9677/feeds/getall";
  static String updatePosts = "9676/feeds/update";
  static String deletePosts = "9676/feeds/delete";

  //Image Post API
  static String imageupload = "9104/imageupload/create";

  // Chat Attachment Upload Service (port 1060)
  static String chatUploadBase = "1060";
  static String chatUploadCreate = "1060/imageupload/create";
  static String chatUploadDelete = "1060/imageupload/delete";
}

// :6550/manager/create
// :6550/manager/update
// :6550/manager/delete
// :6553/manager/getall
// :6553/manager/getbyid

// :6551/talent/create
// :6551/talent/update
// :6551/talent/delete

// :6552/talent/getall
// :6552/talent/getbyid

// :6554/event/create
// :6554/event/update
// :6554/event/delete
// :6555/event/getall
// :6555/event/getbyid
